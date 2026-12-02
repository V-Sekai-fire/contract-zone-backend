# SPDX-License-Identifier: MIT
# Copyright (c) 2026 K. S. Ernest (iFire) Lee
import Config

config :uro, Uro.Endpoint,
  debug_errors: true,
  code_reloader: true,
  check_origin: false

config :uro, Uro.Mailer, adapter: Swoosh.Adapters.Local

config :open_api_spex, :cache_adapter, OpenApiSpex.Plug.NoneCache

config :logger, :console, format: "[$level] $message\n"
config :logger, level: :debug

config :phoenix, :stacktrace_depth, 20
config :phoenix, :plug_init_mode, :runtime

config :uro, Uro.Repo,
  show_sensitive_data_on_connection_error: true,
  database: System.get_env("URO_DATABASE", Path.expand("../priv/uro_dev.db", __DIR__)),
  stacktrace: true,
  migration_lock: false,
  pool_size: 10

config :uro, :webauthn, origin: "http://localhost:4000", rp_id: "localhost"
config :uro, :device_verification_uri, "http://localhost:4000/device"

# The endpoint URL + origins the app reads at boot (prod derives these from URL/FRONTEND_URL/ROOT_ORIGIN
# env in runtime.exs). Dev — and the `mix uro.apigen` spec build, which boots the app — use localhost so
# the app starts without deploy-time secrets.
config :uro,
  url: URI.new!("http://localhost:4000"),
  frontend_url: URI.new!("http://localhost:3000"),
  root_origin: URI.new!("http://localhost:4000")
