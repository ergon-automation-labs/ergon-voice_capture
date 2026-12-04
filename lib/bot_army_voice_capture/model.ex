defmodule BotArmyVoiceCapture.Model do
  @moduledoc """
  Where the weights are and which interpreter can load them — one answer per question.

  Four settings, all configuration, none of them a process. They live here rather than in
  `Transcriber` so that a tool which does *not* start the bot (`mix voice.prefetch`) reads
  exactly what the bot reads. The failure this prevents is quiet: prefetch as one user into
  one HOME, daemon as another into another, and every boot re-downloads three gigabytes
  while both sides report the model as present.

  `WHISPER_MODEL`, `WHISPER_MODEL_DIR`, `WHISPER_PYTHON` and `WHISPER_READY_TIMEOUT_MS` are
  read at boot, in `config/runtime.exs`, so `make deploy-bot` owns them. They used to be in
  `config/config.exs`, which is compiled: the value came from the *builder's* shell, and a
  host-level override changed nothing.

  The default model is multilingual. An English-only model (`medium.en`) was the default
  only while every caller spoke English, and it cannot answer Greek or Tagalog at all. The
  default is the turbo variant because a drill waits on this call: the same decoder as
  `large-v3` with a third of the layers, so a phrase comes back in a couple of seconds on
  CPU instead of five.
  """

  @default_ready_timeout_ms 30_000

  @doc "The model name, as faster-whisper and its cache directories spell it."
  @spec name() :: String.t()
  def name, do: Application.get_env(:bot_army_voice_capture, :whisper_model, "large-v3-turbo")

  @doc """
  `download_root` for faster-whisper, or `nil` for its default under the process's HOME.

  Unset is the honest default: the cache follows HOME, and the daemon's HOME is the
  service account's. Name a directory when you want the weights somewhere stable.
  """
  @spec dir() :: String.t() | nil
  def dir do
    case Application.get_env(:bot_army_voice_capture, :whisper_model_dir) do
      nil -> nil
      "" -> nil
      dir -> dir
    end
  end

  @doc "The `--model-dir` argument for `whisper_server.py`, or `[]` when unnamed."
  @spec dir_args() :: [String.t()]
  def dir_args do
    case dir() do
      nil -> []
      dir -> ["--model-dir", dir]
    end
  end

  @doc """
  The interpreter with `faster_whisper` in it.

  Configured by name when the deployment's PATH is not the operator's PATH — the venv has
  to come before Homebrew's python, and a prefetch run from a shell has no venv at all.
  """
  @spec python() :: String.t() | nil
  def python do
    Application.get_env(:bot_army_voice_capture, :whisper_python) ||
      System.find_executable("python3") || System.find_executable("python")
  end

  @doc """
  How long to wait for the child to say `ready`.

  Not a kill: the port keeps loading and the ready line still arrives, so a first run that
  has to download several gigabytes recovers by itself. Requests that arrive in the
  meantime are told the transcriber is not ready — which is true.
  """
  @spec ready_timeout_ms() :: pos_integer()
  def ready_timeout_ms do
    Application.get_env(
      :bot_army_voice_capture,
      :whisper_ready_timeout_ms,
      @default_ready_timeout_ms
    )
  end
end
