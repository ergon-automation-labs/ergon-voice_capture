defmodule Mix.Tasks.Voice.Prefetch do
  @moduledoc """
  Pulls a Whisper model onto this machine, without starting the bot.

      mix voice.prefetch                      # the configured model
      mix voice.prefetch --model large-v3
      mix voice.prefetch --dir /var/lib/bot_army/voice_capture_bot/.cache
      mix voice.prefetch --dry-run            # what it would run, and where

  The reason this exists is that a model's first load *is* its download: several gigabytes
  inside `load_model()`, which is not a thing to discover while a card is waiting. So the
  weights are fetched ahead of the flip, by the same interpreter and into the same
  `download_root` the daemon will use, and the answer includes how many bytes are now on
  disk — because "it prefetched" is not the same claim as "the files are there".

  The interpreter comes from `:whisper_python` (or `WHISPER_PYTHON`), falling back to
  `python3` on PATH, and the directory from `:whisper_model_dir` — one answer each, shared
  with `BotArmyVoiceCapture.Transcriber`, so a prefetch and a restart cannot disagree about
  whether the model is present.

  Downloads nothing else and starts nothing: the bot's own health endpoint keeps reporting
  what the *running* process loaded, which is the only thing it can know.
  """

  use Mix.Task

  alias BotArmyVoiceCapture.Model

  @shortdoc "Downloads a Whisper model ahead of the daemon's first load"

  @program """
  import glob, json, os, sys
  model = sys.argv[1]
  model_dir = sys.argv[2] if len(sys.argv) > 2 else ""
  try:
      from faster_whisper import WhisperModel
  except Exception as e:
      print(json.dumps({"type": "error", "code": "no_faster_whisper", "message": str(e)}))
      sys.exit(3)
  try:
      WhisperModel(
          model,
          device=os.environ.get("WHISPER_DEVICE", "cpu") or "cpu",
          compute_type=os.environ.get("WHISPER_COMPUTE_TYPE", "float32") or "float32",
          download_root=model_dir or None,
      )
  except Exception as e:
      print(json.dumps({"type": "error", "code": "load_failed", "message": str(e)}))
      sys.exit(4)
  root = model_dir or os.path.join(os.path.expanduser("~"), ".cache", "huggingface", "hub")
  pattern = os.path.join(root, "*faster-whisper-" + model)
  total = 0
  for path in glob.glob(pattern):
      for walk_root, _, files in os.walk(path):
          for name in files:
              try:
                  total += os.path.getsize(os.path.join(walk_root, name))
              except OSError:
                  pass
  print(json.dumps({"type": "ready", "model": model, "dir": root, "bytes": total}))
  """

  @impl Mix.Task
  def run(argv) do
    {opts, _rest, _invalid} =
      OptionParser.parse(argv, strict: [model: :string, dir: :string, dry_run: :boolean])

    Mix.Task.run("app.config")

    model = Keyword.get(opts, :model) || Model.name()
    dir = Keyword.get(opts, :dir) || Model.dir()

    case Model.python() do
      nil ->
        Mix.raise("no python3 on PATH — set WHISPER_PYTHON to the venv that has faster_whisper")

      python ->
        args = ["-c", @program, model] ++ if(dir in [nil, ""], do: [], else: [dir])

        if opts[:dry_run] do
          Mix.shell().info([
            :yellow,
            "would run: ",
            :reset,
            python,
            " -c <prefetch> ",
            Enum.join(args_after_program(args), " ")
          ])

          Mix.shell().info("model: #{model}")
          Mix.shell().info("cache: #{dir || "faster-whisper's default (~/.cache/huggingface)"}")
        else
          prefetch(python, args, model)
        end
    end
  end

  defp args_after_program([_flag, _program | rest]), do: rest

  defp prefetch(python, args, model) do
    Mix.shell().info(
      "pulling #{model} — this is the download the daemon would otherwise do at boot"
    )

    case System.cmd(python, args, stderr_to_stdout: true) do
      {output, 0} ->
        last = output |> String.split("\n", trim: true) |> List.last()

        case last && Jason.decode(last) do
          {:ok, %{"type" => "ready", "bytes" => bytes} = done} ->
            Mix.shell().info([
              :green,
              "ready: #{done["model"]} — #{human(bytes)} in #{done["dir"]}",
              :reset
            ])

          _other ->
            Mix.shell().info(output)
            Mix.raise("prefetch finished without a size — check the output above")
        end

      {output, code} ->
        Mix.shell().error(output)
        Mix.raise("prefetch failed (exit #{code}) — the message above says why")
    end
  end

  defp human(bytes) when bytes >= 1_073_741_824,
    do: "#{Float.round(bytes / 1_073_741_824, 2)} GB"

  defp human(bytes) when bytes >= 1_048_576, do: "#{Float.round(bytes / 1_048_576, 1)} MB"
  defp human(bytes), do: "#{bytes} bytes"
end
