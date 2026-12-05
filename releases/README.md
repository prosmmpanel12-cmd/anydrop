# Anydrop complete source bundle

`anydrop-complete-source-2026-12-05.zip` is based on the user's uploaded `anydrop-complete-v9.zip`, with the current branch fixes overlaid into `project/` and the Termux deployment backend synchronized.

The bundle preserves the source, docs, and Termux setup files. It omits the SQL database export, runtime server logs, and debug signing keystore because the export/logs contain OTP/order records and live local secrets. The original upload remains unchanged on the device.
