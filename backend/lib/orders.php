<?php
/**
 * Anydrop — Order Pricing & Validation Helpers (Phase 3)
 *
 * Single source of truth for cart pricing, used by both
 * POST /cart/validate (preview) and POST /orders (actual placement),
 * so the two can never drift apart. Never trusts client-sent prices/totals —
 * always re-reads menu_items/variants/addons from the DB.
 */

require_once __DIR__ . '/../config/database.php';
require_once __DIR__ . '/settings.php';
require_once __DIR__ . '/delivery_pricing.php';
require_once __DIR__ . '/commission.php';
require_once __DIR__ . '/offers.php';
require_once __DIR__ . '/menu_item_availability.php';

/** Generates a unique order code like QRX-8F3K9A. Retries on the rare collision. */
function generate_order_code(PDO $db): string
{
    $chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // no confusable 0/O/1/I
    for ($attempt = 0; $attempt < 5; $attempt++) {
        $code = 'QRX-';
        for ($i = 0; $i < 6; $i++) {
            $code .= $chars[random_int(0, strlen($chars) - 1)];
        }
        $stmt = $db->prepare('SELECT id FROM orders WHERE order_code = :c LIMIT 1');
        $stmt->execute(['c' => $code]);
        if (!$stmt->fetch()) {
            return $code;
        }
    }
    // Astronomically unlikely fallback.
    return 'QRX-' . strtoupper(bin2hex(random_bytes(4)));
}

/**
 * Validates + prices a cart against live DB data.
 *
 * @param array $items [{ menu_item_id, variant_id?, addon_ids?: [], quantity }]
 * @param float|null $deliveryLat/$deliveryLng — the delivery address's
 *   coordinates, when known (recall.md Phase B item 14, migration 36).
 *   Used to compute a real distance-based delivery fee via
 *   lib/delivery_pricing.php's calculate_delivery_fee(); when either is
 *   missing (no address picked yet, e.g. an early cart/validate.php
 *   preview) the old flat delivery_charge_flat setting is used exactly
 *   as before — nothing regresses for a caller that can't supply them.
 * @return array{
 *   valid: bool,
 *   restaurant: array|null,
 *   line_items: array,
 *   invalid_items: array,
 *   item_total: float, discount_amount: float, delivery_charge: float,
 *   platform_fee: float, tax_amount: float, packing_charge: float,
 *   grand_total: float, commission_amount: float, min_order_amount: float,
 *   coupon_id: int|null, error: string|null
 * }
 */
function price_cart(PDO $db, int $restaurantId, array $items, ?string $couponCode, int $customerId, $scheduledForRaw = null, ?float $deliveryLat = null, ?float $deliveryLng = null): array
{
    $result = [
        'valid' => false,
        'restaurant' => null,
        'line_items' => [],
        'invalid_items' => [],
        'item_total' => 0.0,
        'discount_amount' => 0.0,
        'delivery_charge' => 0.0,
        'delivery_distance_km' => null,
        'platform_fee' => 0.0,
        'tax_amount' => 0.0,
        'packing_charge' => 0.0,
        'grand_total' => 0.0,
        'commission_amount' => 0.0,
        'min_order_amount' => 0.0,
        'coupon_id' => null,
        // recall.md Phase D item 28 / migration 47 — restaurant
        // Offers Engine. Kept as separate fields from coupon_id/
        // discount_amount (never merged) so a bill can show "Item
        // Discount" (this) and "Coupon" (existing) as two distinct
        // lines per doc 20 §42's price-breakdown mock.
        'offer_id' => null,
        'offer_discount_amount' => 0.0,
        'offer_title' => null,
        'free_delivery_offer_id' => null,
        'free_delivery_discount_amount' => 0.0,
        'free_delivery_offer_title' => null,
        'error' => null,
    ];

    if (empty($items)) {
        $result['error'] = 'empty_cart';
        return $result;
    }

    $rStmt = $db->prepare("SELECT * FROM restaurants WHERE id = :id AND deleted_at IS NULL LIMIT 1");
    $rStmt->execute(['id' => $restaurantId]);
    $restaurant = $rStmt->fetch();
    if (!$restaurant) {
        $result['error'] = 'restaurant_not_found';
        return $result;
    }
    $result['restaurant'] = $restaurant;
    // Exposed always (not just on the below_min_order_amount error) so
    // callers like cart/validate.php can show a live "add ₹X more" amount
    // as the user edits their cart, not only once they hit Place Order.
    $result['min_order_amount'] = (float) $restaurant['min_order_amount'];

    if ($restaurant['status'] !== 'approved') {
        $result['error'] = 'restaurant_unavailable';
        return $result;
    }

    // I4 follow-up (docs/16 Part B, point 3) — restaurants.operational_status
    // already gates restaurants/list.php's is_open_now, but nothing on the
    // order-placement path checked it, so a paused restaurant could still
    // receive orders (stale cached list, deep link, a scheduled order
    // placed earlier now coming due). Checked here — the shared
    // price_cart() — rather than only in orders/create.php, so
    // cart/validate.php's checkout-screen check (see that file's kdoc:
    // "the authoritative price/availability check") catches it too, not
    // just the final place-order call.
    if ($restaurant['operational_status'] !== 'open') {
        $result['error'] = 'restaurant_not_accepting_orders';
        return $result;
    }

    // Bug fix (2026-08-13) — the check above only caught the on-demand
    // pause (operational_status busy/temp_closed/etc.), never the
    // restaurant's fixed opening_time/closing_time/working_days schedule.
    // restaurants/list.php's is_open_now already factors all of that in
    // (operational_status === 'open' AND today's a working day AND current
    // time is within the window) to decide what shows as "open" on the
    // Home/list screens, but nothing on the order-placement path re-checked
    // it — so a restaurant well past closing_time (operational_status still
    // sitting at its 'open' default) could still have orders placed against
    // it. Only applies to "Now" orders: a scheduled order's slot is checked
    // against ITS OWN target time by validate_scheduled_for() below/after
    // this function returns, not against right-now, so we skip this
    // right-now check whenever a scheduled_for was sent.
    if ($scheduledForRaw === null || $scheduledForRaw === '') {
        if ($restaurant['opening_time'] && $restaurant['closing_time']) {
            $nowTs = time();
            $currentTime = date('H:i:s', $nowTs);
            $currentDow = (int) date('N', $nowTs); // 1 (Mon) - 7 (Sun)
            $days = explode(',', (string) $restaurant['working_days']);
            $dayMatches = in_array((string) $currentDow, $days, true);
            $timeMatches = ($currentTime >= $restaurant['opening_time'] && $currentTime <= $restaurant['closing_time']);
            if (!$dayMatches || !$timeMatches) {
                $result['error'] = 'restaurant_closed';
                return $result;
            }
        }
    }

    $dueLimit = (float) get_setting('restaurant_due_limit', 2000);
    if ((float) $restaurant['current_due'] >= $dueLimit) {
        $result['error'] = 'restaurant_unavailable';
        return $result;
    }

    $itemTotal = 0.0;
    $lineItems = [];
    $invalid = [];

    foreach ($items as $line) {
        $menuItemId = (int) ($line['menu_item_id'] ?? 0);
        $qty = max(1, (int) ($line['quantity'] ?? 1));

        $iStmt = $db->prepare(
            'SELECT * FROM menu_items WHERE id = :id AND restaurant_id = :rid AND deleted_at IS NULL LIMIT 1'
        );
        $iStmt->execute(['id' => $menuItemId, 'rid' => $restaurantId]);
        $item = $iStmt->fetch();

        if (!$item || !$item['is_available']) {
            $invalid[] = ['menu_item_id' => $menuItemId, 'reason' => !$item ? 'not_found' : 'unavailable'];
            continue;
        }
        // today.md §1 / migration 62 — server-authoritative time-window
        // check, same "never trust the client, price_cart() is the one
        // place that decides what's actually orderable" reasoning this
        // function already applies to the raw is_available toggle above.
        // NOTE: checked against the real current time, not $scheduledForRaw
        // — a "schedule for later" order placed now for an item's
        // available window later today isn't accounted for. Flagged as a
        // known follow-up gap (see docs/68_...md), same pattern this
        // codebase already uses for other partially-covered interactions
        // (e.g. docs/PENDING.md item 27's delivery-radius/search gap).
        if (!is_menu_item_available_now($item)) {
            $invalid[] = ['menu_item_id' => $menuItemId, 'reason' => 'unavailable'];
            continue;
        }

        $unitPrice = (float) $item['price'];
        $discountPercent = min(100, max(0, (float) $item['discount_percent']));
        if ($discountPercent > 0) {
            $unitPrice = round($unitPrice * (1 - $discountPercent / 100), 2);
        }

        $variantName = null;
        if (!empty($line['variant_id'])) {
            $vStmt = $db->prepare('SELECT * FROM menu_item_variants WHERE id = :id AND menu_item_id = :mid LIMIT 1');
            $vStmt->execute(['id' => (int) $line['variant_id'], 'mid' => $menuItemId]);
            $variant = $vStmt->fetch();
            if (!$variant) {
                $invalid[] = ['menu_item_id' => $menuItemId, 'reason' => 'invalid_variant'];
                continue;
            }
            $unitPrice += (float) $variant['price_delta'];
            $variantName = $variant['name'];
        }

        $addonNames = [];
        $addonTotal = 0.0;
        foreach ((array) ($line['addon_ids'] ?? []) as $addonId) {
            $aStmt = $db->prepare(
                'SELECT * FROM menu_item_addons WHERE id = :id AND menu_item_id = :mid AND is_active = 1 LIMIT 1'
            );
            $aStmt->execute(['id' => (int) $addonId, 'mid' => $menuItemId]);
            $addon = $aStmt->fetch();
            if (!$addon) {
                $invalid[] = ['menu_item_id' => $menuItemId, 'reason' => 'invalid_addon'];
                continue 2;
            }
            $addonNames[] = ['id' => (int) $addon['id'], 'name' => $addon['name'], 'price' => (float) $addon['price']];
            $addonTotal += (float) $addon['price'];
        }

        $lineUnitPrice = round($unitPrice + $addonTotal, 2);
        $subtotal = round($lineUnitPrice * $qty, 2);
        $itemTotal += $subtotal;

        // §2.6 — per-item cooking request from the dish-customization sheet
        // (e.g. "less spicy", "no onion or garlic"). Trimmed and capped to a
        // sane length server-side — never trust client-sent free text length.
        $specialInstructions = trim((string) ($line['special_instructions'] ?? ''));
        if ($specialInstructions !== '') {
            $specialInstructions = mb_substr($specialInstructions, 0, 200);
        } else {
            $specialInstructions = null;
        }

        // recall.md Phase C items 20-23 / migration 38 — per-line
        // commission, since category/area rules mean two lines on the
        // SAME order can legitimately carry different rates (e.g. a
        // cold drink alongside regular food). Resolved and snapshotted
        // here (not recomputed later) for the same reason
        // item_name_snapshot/unit_price already are — a later category
        // reassignment or rule change must never silently change a
        // historical order's numbers.
        $lineCategoryIds = get_food_category_ids_for_menu_item($db, $menuItemId);
        $lineCommission = get_effective_commission_rate(
            $db,
            $lineCategoryIds,
            $restaurant['area_id'] !== null ? (int) $restaurant['area_id'] : null,
            $restaurant['commission_percent'] !== null ? (float) $restaurant['commission_percent'] : null
        );
        $lineCommissionAmount = round($subtotal * $lineCommission['percent'] / 100, 2);

        $lineItems[] = [
            'menu_item_id' => $menuItemId,
            'item_name_snapshot' => $item['name'],
            'variant_name' => $variantName,
            // migration 94, item #17 — display-only, frozen at order time,
            // same "never let a later menu edit silently change a past
            // order's receipt" reasoning item_name_snapshot/unit_price
            // already apply on this same array. $item['unit_type'] always
            // has a real value (schema default 'piece'), never null.
            'unit_type' => $item['unit_type'],
            'unit_quantity' => $item['unit_quantity'] ?? null,
            'quantity' => $qty,
            'unit_price' => $lineUnitPrice,
            'addons_json' => json_encode($addonNames),
            'special_instructions' => $specialInstructions,
            'subtotal' => $subtotal,
            'commission_percent' => $lineCommission['percent'],
            'commission_amount' => $lineCommissionAmount,
        ];
    }

    $result['invalid_items'] = $invalid;
    $result['line_items'] = $lineItems;

    if (empty($lineItems)) {
        $result['error'] = 'no_valid_items';
        return $result;
    }

    // H4 fix (2026-08-10): this used to `return $result` immediately here,
    // same class of bug the coupon block below already had a fix + comment
    // for — an early return here skips delivery/platform/tax/grand_total
    // entirely, so a below-minimum cart (e.g. a ₹30 item under a ₹50
    // min_order_amount) shipped the app a ₹0.00 bill instead of a real one.
    // Stash the error and fall through so pricing (and any coupon) still
    // computes normally; the app decides whether to block "Place Order" on
    // `warning === 'below_min_order_amount'` separately from bill preview.
    if ($itemTotal < (float) $restaurant['min_order_amount']) {
        $result['error'] = 'below_min_order_amount';
    }

    // Coupon
    // NOTE: every early-return below (invalid_coupon, coupon_min_order_not_met,
    // coupon_usage_limit_reached) must still fall through to the normal totals
    // calculation with $discount left at 0 — a bad coupon code should zero out
    // the *discount*, not the entire bill. We used to `return $result` directly
    // from inside this block, which skipped delivery/platform/tax/grand_total
    // entirely and sent the app a ₹0.00 bill. Instead, stash the error and
    // `break` out of the coupon check so pricing always continues below.
    $discount = 0.0;
    $couponId = null;
    // Migration 49 — set only when the typed code resolved to a
    // coupon_based promo_offers row (never a real coupons row). Folded
    // into the $offerId/$offerDiscount/$offerTitle slot below (that's
    // the column wired to offer_usages, which is what a promo_offers
    // row must record against) rather than $couponId, but still
    // competes for the coupon "slot" in the stacking rule the same way
    // a real coupon does — see the merge right after select_best_auto_offer()
    // below. $codeOfferFreeUnits/$codeOfferFreeItemLabel carry a
    // buy_x_get_y code-offer's synthetic free-item row the same way the
    // auto path's $offerFreeUnits/$offerFreeItemLabel already do.
    $codeOfferId = null;
    $codeOfferDiscount = 0.0;
    $codeOfferTitle = null;
    $codeOfferType = null;
    $codeOfferFreeUnits = 0;
    $codeOfferFreeItemLabel = null;
    if (!empty($couponCode)) {
        do {
            $cStmt = $db->prepare(
                'SELECT * FROM coupons WHERE code = :code AND is_active = 1
                 AND is_archived = 0
                 AND (restaurant_id IS NULL OR restaurant_id = :rid)
                 AND (valid_from IS NULL OR valid_from <= NOW())
                 AND (valid_until IS NULL OR valid_until >= NOW()) LIMIT 1'
            );
            $cStmt->execute(['code' => strtoupper(trim($couponCode)), 'rid' => $restaurantId]);
            $coupon = $cStmt->fetch();

            if ($coupon) {
                if ($itemTotal < (float) $coupon['min_order_amount']) {
                    $result['error'] = 'coupon_min_order_not_met';
                    break;
                }
                if ($coupon['usage_limit_per_user'] !== null) {
                    $uStmt = $db->prepare(
                        'SELECT COUNT(*) AS c FROM coupon_usages WHERE coupon_id = :cid AND customer_id = :uid'
                    );
                    $uStmt->execute(['cid' => $coupon['id'], 'uid' => $customerId]);
                    if ((int) $uStmt->fetch()['c'] >= (int) $coupon['usage_limit_per_user']) {
                        $result['error'] = 'coupon_usage_limit_reached';
                        break;
                    }
                }
                if ($coupon['usage_limit_total'] !== null) {
                    $tStmt = $db->prepare('SELECT COUNT(*) AS c FROM coupon_usages WHERE coupon_id = :cid');
                    $tStmt->execute(['cid' => $coupon['id']]);
                    if ((int) $tStmt->fetch()['c'] >= (int) $coupon['usage_limit_total']) {
                        $result['error'] = 'coupon_usage_limit_reached';
                        break;
                    }
                }

                $discount = $coupon['discount_type'] === 'percent'
                    ? round($itemTotal * (float) $coupon['discount_value'] / 100, 2)
                    : (float) $coupon['discount_value'];
                if ($coupon['max_discount_amount'] !== null) {
                    $discount = min($discount, (float) $coupon['max_discount_amount']);
                }
                $discount = min($discount, $itemTotal);
                $couponId = (int) $coupon['id'];
                break;
            }

            // Migration 49 — not a real coupon code; try a restaurant's
            // own coupon_based offer before giving up as invalid_coupon.
            // $lineItems/$itemTotal are already built (line-pricing loop
            // above this whole block) so compute_offer_discount() below
            // has real cart data to match against.
            $codeOffer = find_coupon_based_offer_by_code($db, $restaurantId, (string) $couponCode);
            if (!$codeOffer) {
                $result['error'] = 'invalid_coupon';
                break;
            }
            if (!is_offer_eligible($db, $codeOffer, $lineItems, $itemTotal, $customerId)) {
                // Same single generic message a real coupon's min-order
                // failure uses — is_offer_eligible() itself doesn't say
                // *which* check failed, and min_order_amount is by far
                // the most common reason a customer would hit this, so
                // this reuses that existing, already-translated message
                // rather than introducing a new error code+string pair
                // for what's the same underlying "not usable yet" idea.
                $result['error'] = 'coupon_min_order_not_met';
                break;
            }
            $computed = compute_offer_discount($db, $codeOffer, $lineItems);
            if ($computed['discount'] <= 0) {
                $result['error'] = 'coupon_min_order_not_met';
                break;
            }
            $codeOfferId = (int) $codeOffer['id'];
            $codeOfferDiscount = $computed['discount'];
            $codeOfferTitle = $codeOffer['title'];
            $codeOfferType = $codeOffer['offer_type'];
            $codeOfferFreeUnits = (int) $computed['free_units'];
            $codeOfferFreeItemLabel = $computed['item_label'];
        } while (false);
    }

    // recall.md Phase D item 28 / migration 47 — restaurant Offers
    // Engine, auto-applied (no code entry, unlike the coupon block
    // above). Runs AFTER the coupon block so both discounts exist
    // before totals below, but is otherwise fully independent of it —
    // doc 20 §13's stacking rule allows exactly one of each
    // simultaneously (1 item/restaurant offer + 1 coupon + 1 delivery
    // offer), never offer-vs-offer competition for the same slot. A
    // bad/no-match offer situation is never an "error" the way an
    // invalid coupon code is — there's no user-entered code to be
    // wrong about, so this silently contributes 0 when nothing
    // eligible matches, rather than setting $result['error'].
    $offerDiscount = 0.0;
    $offerId = null;
    $offerTitle = null;
    $offerType = null;
    $offerFreeUnits = 0;
    $offerFreeItemLabel = null;
    $couponDisabledByOffer = false;
    $bestOffer = select_best_auto_offer($db, $restaurantId, $lineItems, $itemTotal, $customerId);
    if ($bestOffer !== null) {
        $offerDiscount = $bestOffer['discount'];
        $offerId = (int) $bestOffer['offer']['id'];
        $offerTitle = $bestOffer['offer']['title'];
        $offerType = $bestOffer['offer']['offer_type'];
        $offerFreeUnits = (int) $bestOffer['free_units'];
        $offerFreeItemLabel = $bestOffer['item_label'];

        // Migration 48 — per-offer coupon-stacking toggle (app owner
        // ask: "allow user to use coupon on offer item or not"). The
        // coupon block above already ran and may have set $discount/
        // $couponId — if the offer that actually won this cart's
        // single item/restaurant-offer slot says no, drop the coupon
        // here rather than earlier, since which offer wins can itself
        // depend on the cart contents and isn't known until now. This
        // never re-opens invalid_coupon/coupon_min_order_not_met/etc.
        // — those already-set errors are about the code itself, not
        // about stacking, so they're left alone; a valid-but-now-
        // blocked coupon just silently contributes 0, same "not an
        // error, just a non-match" convention $offerDiscount itself
        // already uses when an offer's scope matches nothing.
        if ($couponId !== null && empty($bestOffer['offer']['allow_coupon_stacking'])) {
            $couponDisabledByOffer = true;
            $discount = 0.0;
            $couponId = null;
        }
        // Migration 49 — a typed coupon_based-offer code fills the same
        // "coupon" stacking slot a real coupon does (app owner's own
        // framing: coupon_based offers are entered exactly like a
        // coupon), so it's governed by the SAME allow_coupon_stacking
        // toggle on whichever auto default offer just won the item/
        // restaurant-offer slot above — dropped here on the identical
        // stacking-conflict basis as the real-coupon branch just above,
        // never a separate rule.
        if ($codeOfferId !== null && empty($bestOffer['offer']['allow_coupon_stacking'])) {
            $couponDisabledByOffer = true;
            $codeOfferId = null;
            $codeOfferDiscount = 0.0;
        }
    }
    // Migration 49 — the auto default offer (if any) already claimed
    // the $offerId/$offerDiscount slot above; a coupon_based offer
    // entered by code only takes that slot when no auto offer won it
    // at all (offer-vs-offer competition for the one slot was never
    // meant to happen per doc 20 §13 — a coupon_based offer's code is
    // effectively "spend the coupon slot on an offer instead", not a
    // second simultaneous item/restaurant offer).
    if ($codeOfferId !== null && $offerId === null) {
        $offerId = $codeOfferId;
        $offerDiscount = $codeOfferDiscount;
        $offerTitle = $codeOfferTitle;
        $offerType = $codeOfferType;
        $offerFreeUnits = $codeOfferFreeUnits;
        $offerFreeItemLabel = $codeOfferFreeItemLabel;
    }
    // Never let item discount + coupon discount together exceed the
    // item total itself — same defensive floor the coupon block
    // already applies to itself alone (`min($discount, $itemTotal)`),
    // extended here since the two now combine.
    if ($discount + $offerDiscount > $itemTotal) {
        $offerDiscount = max(0.0, $itemTotal - $discount);
    }

    // recall.md Phase B item 14 / migration 36 — distance-based delivery
    // fee, replacing the old flat delivery_charge_flat as the default
    // calculation (that setting is now only the fallback used inside
    // calculate_delivery_fee() itself when a distance can't be computed).
    // Restaurant's own latitude/longitude (already exists, set via
    // restaurant/profile-update.php's map-picker flow) + the delivery
    // address's lat/lng passed into this function. Restaurant's own
    // area_id passed too (2026-09-07) so calculate_delivery_fee() can
    // combine both sides and charge whichever is stricter (higher).
    $restaurantLat = $restaurant['latitude'] !== null ? (float) $restaurant['latitude'] : null;
    $restaurantLng = $restaurant['longitude'] !== null ? (float) $restaurant['longitude'] : null;
    $restaurantAreaId = $restaurant['area_id'] !== null ? (int) $restaurant['area_id'] : null;
    $deliveryPricing = calculate_delivery_fee($db, $restaurantLat, $restaurantLng, $deliveryLat, $deliveryLng, $restaurantAreaId);
    $deliveryCharge = $deliveryPricing['fee'];

    // Free-delivery offer — its own stacking slot (doc 20 §13), never
    // competes with the item/restaurant offer above. Applied after the
    // delivery fee itself is known, since the discount is capped at
    // whatever that fee actually is (see select_best_free_delivery_offer()).
    $freeDeliveryDiscount = 0.0;
    $freeDeliveryOfferId = null;
    $freeDeliveryOfferTitle = null;
    $bestFreeDelivery = select_best_free_delivery_offer($db, $restaurantId, $itemTotal, $deliveryCharge, $customerId);
    if ($bestFreeDelivery !== null) {
        $freeDeliveryDiscount = $bestFreeDelivery['discount'];
        $freeDeliveryOfferId = (int) $bestFreeDelivery['offer']['id'];
        $freeDeliveryOfferTitle = $bestFreeDelivery['offer']['title'];
    }

    $platformFee = (float) get_setting('platform_fee_flat', 5);
    // Migration 95 (item #28) — a restaurant can opt to absorb the
    // platform's packing charge itself rather than pass it on to its
    // own customers; packing_charge_flat is still a single platform-wide
    // setting (unchanged), this only decides whether THIS restaurant's
    // customers see it on their bill. Checked as a real column, not
    // ?? 0-defaulted, since restaurants.waives_packing_charge is
    // NOT NULL DEFAULT 0 from the migration itself — every row has a
    // real 0 or 1 the moment that migration runs, same as is_veg/
    // is_available/every other boolean column on this table.
    $packingCharge = ((bool) $restaurant['waives_packing_charge'])
        ? 0.0
        : (float) get_setting('packing_charge_flat', 0);
    $taxPercent = (float) get_setting('tax_percent', 5);
    // Tax base is item_total net of BOTH discounts (coupon + offer) —
    // doc 20 §2's price-breakdown order computes Tax after Item
    // Discount and Coupon Discount are already subtracted, never
    // before. Delivery fee (or its free-delivery waiver) never enters
    // the tax base either way, same as before this migration.
    $taxAmount = round(($itemTotal - $discount - $offerDiscount) * $taxPercent / 100, 2);

    $grandTotal = round(
        $itemTotal - $discount - $offerDiscount
        + ($deliveryCharge - $freeDeliveryDiscount)
        + $platformFee + $packingCharge + $taxAmount,
        2
    );
    // recall.md Phase C items 20-23 / migration 38 — order-level
    // commission_amount is now just the sum of each line's own
    // snapshot above (get_effective_commission_rate() per line), not a
    // single flat itemTotal × restaurant.commission_percent — a
    // restaurant-flat rate is still exactly what each line resolves to
    // when no category/area rule overrides it, so a restaurant with no
    // commission_rules configured sees identical numbers to before this
    // migration.
    $commissionAmount = round(array_sum(array_column($lineItems, 'commission_amount')), 2);

    $result['valid'] = empty($invalid);
    $result['item_total'] = round($itemTotal, 2);
    $result['discount_amount'] = $discount;
    $result['delivery_charge'] = $deliveryCharge;
    // Breakdown exposed alongside the charge itself so the checkout
    // screen can show "Delivery fee (2.3 km)" instead of a bare number
    // — never used to recompute anything client-side, purely display.
    $result['delivery_distance_km'] = $deliveryPricing['distance_km'];
    $result['platform_fee'] = $platformFee;
    $result['packing_charge'] = $packingCharge;
    $result['tax_amount'] = $taxAmount;
    $result['grand_total'] = $grandTotal;
    $result['commission_amount'] = $commissionAmount;
    $result['coupon_id'] = $couponId;
    $result['offer_id'] = $offerId;
    $result['offer_discount_amount'] = $offerDiscount;
    $result['offer_title'] = $offerTitle;
    $result['offer_type'] = $offerType;
    // buy_x_get_y only (e.g. B1G1) — lets the cart/checkout screen
    // render a synthetic "<item_label> x<offer_free_units> FREE — ₹0"
    // row alongside the real line items, rather than only showing the
    // aggregate rupee discount. 0/null for every other offer type,
    // which discounts money off an existing line instead of granting
    // a distinct free unit.
    $result['offer_free_units'] = $offerFreeUnits;
    $result['offer_free_item_label'] = $offerFreeItemLabel;
    // Migration 48 — true when a coupon the customer entered/had
    // applied was dropped because the auto-applied offer above has
    // allow_coupon_stacking=0. The checkout screen should surface this
    // (e.g. "Coupon not applicable with this offer") rather than
    // silently showing a lower discount than the customer expected.
    $result['coupon_disabled_by_offer'] = $couponDisabledByOffer;
    $result['free_delivery_offer_id'] = $freeDeliveryOfferId;
    $result['free_delivery_discount_amount'] = $freeDeliveryDiscount;
    $result['free_delivery_offer_title'] = $freeDeliveryOfferTitle;

    return $result;
}

/** Shapes an `orders` row + its items for API responses (customer/restaurant views). */
/**
 * I4 — "Schedule for later", same-day only (app owner's explicit scope call:
 * no date picker, just a same-day time slot). Validates the raw string the
 * client sent against the *current* server time and the restaurant's
 * opening_time/closing_time — never trusts the client's idea of "today" or
 * "is that slot even open".
 *
 * Returns ['error' => null, 'value' => 'Y-m-d H:i:s'|null] on success
 * (null value = no schedule requested, i.e. a normal "Now" order), or
 * ['error' => <code>, 'value' => null] on a bad slot.
 */
function validate_scheduled_for(array $restaurant, $raw): array
{
    if ($raw === null || $raw === '') {
        return ['error' => null, 'value' => null];
    }

    $ts = is_string($raw) ? strtotime($raw) : false;
    if ($ts === false) {
        return ['error' => 'invalid_scheduled_time', 'value' => null];
    }

    $now = time();
    // Same calendar day only — reject anything not dated "today" in the
    // server's timezone, per app owner's scope call (no future-date picker).
    if (date('Y-m-d', $ts) !== date('Y-m-d', $now)) {
        return ['error' => 'scheduled_time_not_today', 'value' => null];
    }

    // Minimum lead time so the restaurant/rider actually have a chance to
    // act on it — same 20-minute floor the "ASAP" ETA already assumes
    // elsewhere in this file (see estimated prep+delivery in format_order
    // callers). A slot in the past or seconds away isn't "scheduling" it,
    // it's just a confusing "Now" order.
    $minLeadSeconds = 20 * 60;
    if ($ts < $now + $minLeadSeconds) {
        return ['error' => 'scheduled_time_too_soon', 'value' => null];
    }

    // Bound to the restaurant's open hours for today, if configured. A
    // restaurant with no hours set (both NULL) is treated as always-open,
    // same assumption restaurants/list.php's is_open_now falls back to.
    $opening = $restaurant['opening_time'] ?? null;
    $closing = $restaurant['closing_time'] ?? null;
    if ($opening && $closing) {
        $today = date('Y-m-d', $now);
        $openTs = strtotime("$today $opening");
        $closeTs = strtotime("$today $closing");
        if ($openTs !== false && $closeTs !== false && $closeTs > $openTs) {
            // Only handles same-day open/close windows (e.g. 09:00–23:00).
            // Restaurants open past midnight aren't modelled here — same
            // limitation the rest of this codebase has around opening_time/
            // closing_time, not something new introduced by this feature.
            if ($ts < $openTs || $ts > $closeTs) {
                return ['error' => 'scheduled_time_outside_open_hours', 'value' => null];
            }
        }
    }

    return ['error' => null, 'value' => date('Y-m-d H:i:s', $ts)];
}

function format_order(PDO $db, array $order): array
{
    $itemsStmt = $db->prepare('SELECT * FROM order_items WHERE order_id = :id');
    $itemsStmt->execute(['id' => $order['id']]);
    $items = array_map(function ($i) {
        return [
            'id' => (int) $i['id'],
            'menu_item_id' => $i['menu_item_id'] !== null ? (int) $i['menu_item_id'] : null,
            'name' => $i['item_name_snapshot'],
            // migration 94, item #17 — frozen at order time, see
            // price_cart()'s kdoc. Both null for every order placed
            // before this migration (order_items has no backfill —
            // same "history just doesn't have it" stance this codebase
            // already takes for other added-later snapshot columns).
            'unit_type' => $i['unit_type'] ?? null,
            'unit_quantity' => $i['unit_quantity'] ?? null,
            'variant_name' => $i['variant_name'],
            'quantity' => (int) $i['quantity'],
            'unit_price' => (float) $i['unit_price'],
            'addons' => $i['addons_json'] ? json_decode($i['addons_json'], true) : [],
            'subtotal' => (float) $i['subtotal'],
        ];
    }, $itemsStmt->fetchAll());

    $histStmt = $db->prepare('SELECT status, changed_by_type, note, created_at FROM order_status_history WHERE order_id = :id ORDER BY id ASC');
    $histStmt->execute(['id' => $order['id']]);

    // Part 13 — restaurant name + rider_id, so the app can build the "Rate
    // this order" prompt (label + whether to show a delivery-rating row)
    // without a second round-trip to restaurants/menu.php.
    $rStmt = $db->prepare('SELECT name FROM restaurants WHERE id = :id LIMIT 1');
    $rStmt->execute(['id' => $order['restaurant_id']]);
    $restaurantName = $rStmt->fetch()['name'] ?? null;

    // Item 25 (Refund System, migration 42b) — surfaced directly on the
    // order object rather than a separate endpoint, since the order
    // status screen already fetches/polls this and recall.md section
    // 19 wants Amount/Reason/Method/Expected date/Reference/Timeline
    // shown alongside the order it belongs to. Plain read, no
    // lib/refunds.php require needed (that file pulls in ledger.php/
    // audit.php/notifications.php for its write path, unnecessary here).
    $refundStmt = $db->prepare('SELECT * FROM refunds WHERE order_id = :id LIMIT 1');
    $refundStmt->execute(['id' => $order['id']]);
    $refundRow = $refundStmt->fetch();
    $refund = $refundRow ? [
        'id' => (int) $refundRow['id'],
        'amount' => (float) $refundRow['amount'],
        'reason' => $refundRow['reason'],
        'status' => $refundRow['status'],
        'method' => $refundRow['method'],
        'reference' => $refundRow['refund_reference'],
        'reject_reason' => $refundRow['reject_reason'],
        'expected_by_date' => $refundRow['expected_by_date'],
        'timeline' => array_values(array_filter([
            $refundRow['requested_at'] ? ['status' => 'requested', 'at' => $refundRow['requested_at']] : null,
            $refundRow['approved_at'] ? ['status' => 'approved', 'at' => $refundRow['approved_at']] : null,
            $refundRow['processing_at'] ? ['status' => 'processing', 'at' => $refundRow['processing_at']] : null,
            $refundRow['refunded_at'] ? ['status' => 'refunded', 'at' => $refundRow['refunded_at']] : null,
            $refundRow['rejected_at'] ? ['status' => 'rejected', 'at' => $refundRow['rejected_at']] : null,
        ])),
    ] : null;

    return [
        'id' => (int) $order['id'],
        'order_code' => $order['order_code'],
        'restaurant_id' => (int) $order['restaurant_id'],
        'restaurant_name' => $restaurantName,
        'rider_id' => $order['rider_id'] !== null ? (int) $order['rider_id'] : null,
        'status' => $order['status'],
        'item_total' => (float) $order['item_total'],
        'delivery_charge' => (float) $order['delivery_charge'],
        'platform_fee' => (float) $order['platform_fee'],
        'packing_charge' => (float) $order['packing_charge'],
        'tax_amount' => (float) $order['tax_amount'],
        'discount_amount' => (float) $order['discount_amount'],
        // recall.md Phase D item 28 / migration 47 — restaurant Offers
        // Engine snapshot, distinct from discount_amount (the coupon)
        // per doc 20 §42's price-breakdown mock. offer_title/
        // free_delivery_offer_title are read live from
        // promo_offers (not snapshotted onto the order row) —
        // fine for now since nothing here lets a restaurant rename an
        // offer after the fact (offers-update.php's title field
        // exists, so this is a known small gap: renaming an offer
        // would change how an old order's bill displays its label,
        // though never the amount, which orders.offer_discount_amount
        // does snapshot). Flagged for a future title-snapshot column
        // if that turns out to matter in practice.
        'offer_id' => $order['offer_id'] !== null ? (int) $order['offer_id'] : null,
        'offer_discount_amount' => (float) ($order['offer_discount_amount'] ?? 0),
        'free_delivery_offer_id' => $order['free_delivery_offer_id'] !== null ? (int) $order['free_delivery_offer_id'] : null,
        'free_delivery_discount_amount' => (float) ($order['free_delivery_discount_amount'] ?? 0),
        'grand_total' => (float) $order['grand_total'],
        'payment_method' => $order['payment_method'],
        'payment_status' => $order['payment_status'],
        'delivery_instructions' => $order['delivery_instructions'],
        // Plan doc 127 §4 / 128 — the cancel-retention flow's "change
        // delivery address" bottom sheet needs this to highlight/exclude
        // the order's current address in the saved-addresses picker.
        // Wasn't exposed before this since nothing previously needed a
        // client-visible read of an already-placed order's address id.
        'delivery_address_id' => $order['delivery_address_id'] !== null ? (int) $order['delivery_address_id'] : null,
        // I4 — 'Y-m-d H:i:s' or null ("Now" order). Restaurant/rider apps
        // don't consume this yet (not built this session), but the field
        // is safe to expose already since it's just null until I4's create
        // path starts populating it.
        'scheduled_for' => $order['scheduled_for'] ?? null,
        'estimated_prep_minutes' => $order['estimated_prep_minutes'] !== null ? (int) $order['estimated_prep_minutes'] : null,
        'created_at' => $order['created_at'],
        'items' => $items,
        'status_history' => $histStmt->fetchAll(),
        'refund' => $refund,
    ];
}

function insert_status_history(PDO $db, int $orderId, string $status, string $changedByType, ?int $changedById = null, ?string $note = null): void
{
    $stmt = $db->prepare(
        'INSERT INTO order_status_history (order_id, status, changed_by_type, changed_by_id, note) VALUES (:o, :s, :t, :i, :n)'
    );
    $stmt->execute(['o' => $orderId, 's' => $status, 't' => $changedByType, 'i' => $changedById, 'n' => $note]);
}
