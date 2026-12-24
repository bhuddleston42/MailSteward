set -eu
lua5.1 tests/check-draft-defaults.lua .
lua5.1 tests/check-standalone-panel.lua .
lua5.1 tests/check-outgoing-engine.lua .
lua5.1 tests/check-send-guard.lua .
lua5.1 tests/check-send-refresh.lua .
lua5.1 tests/check-host.lua .
lua5.1 tests/check-order-ui.lua .
lua5.1 tests/check-order-bank.lua .
lua5.1 tests/check-craft-orders.lua .
