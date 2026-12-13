# Legend Craft server

Accounts, shared mod files and notifications. No npm packages needed.

Run locally: `node server.js` (port 3000, or set `PORT`).
Data is saved in `data/` (set `DATA_DIR` to a persistent disk on your host).

Deploy: create a Node web service from this folder, start command `node server.js`,
and set `DATA_DIR` to a persistent disk path if the host offers one.
Put the public URL in the GitHub repo variable `SERVER_URL`.
