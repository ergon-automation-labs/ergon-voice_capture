import Config

nats_host = System.get_env("NATS_HOST") || "localhost"
nats_port = String.to_integer(System.get_env("NATS_PORT") || "4223")

config :bot_army_library_runtime, :nats,
  servers: [{nats_host, nats_port}],
  ping_interval: 30_000,
  max_reconnect_attempts: 10,
  reconnect_delay_ms: 1000

# Whisper settings, read at boot so the deployment owns them (2026-12-04). They were in
# config/config.exs, which is evaluated when the release is *built*: a machine that built
# the tarball with no WHISPER_MODEL in its shell baked in whichever default the code had,
# and every `make deploy-bot` afterwards was a no-op for this knob. Multilingual by
# default, because the household speaks more than one language.
if config_env() != :test do
  config :bot_army_voice_capture,
    whisper_model: System.get_env("WHISPER_MODEL") || "large-v3-turbo",
    whisper_model_dir: System.get_env("WHISPER_MODEL_DIR"),
    whisper_python: System.get_env("WHISPER_PYTHON"),
    whisper_ready_timeout_ms:
      String.to_integer(System.get_env("WHISPER_READY_TIMEOUT_MS") || "120000")

  config :bot_army_voice_capture, :http,
    enabled: System.get_env("BOT_ARMY_VOICE_CAPTURE_HTTP_ENABLED") in ~w(1 true yes),
    port: String.to_integer(System.get_env("BOT_ARMY_VOICE_CAPTURE_HTTP_PORT") || "39901"),
    ip: {0, 0, 0, 0},
    auth_token: System.get_env("BOT_ARMY_VOICE_CAPTURE_HTTP_TOKEN")
end
