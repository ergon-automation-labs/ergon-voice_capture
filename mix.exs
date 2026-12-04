defmodule BotArmyVoiceCapture.MixProject do
  use Mix.Project

  def project do
    [
      app: :bot_army_voice_capture,
      version: "0.2.2",
      elixir: "~> 1.14",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      # `mix voice.prefetch` is a Mix task, so it calls `Mix.raise/1` and `Mix.shell/0`.
      # Both are in the `mix` application, which dialyxir leaves out of the PLT by default:
      # without this line the task dialyzes as "unknown_function" and `make publish-release`
      # fails on code that compiles and runs. A tool we ship is not exempt from the gate.
      dialyzer: [plt_add_apps: [:mix]],
      releases: [
        voice_capture_bot: [
          applications: [bot_army_voice_capture: :permanent]
        ]
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {BotArmyVoiceCapture.Application, []}
    ]
  end

  defp deps do
    [
      {:bot_army_library_core, path: "../bot_army_library_core"},
      {:bot_army_library_runtime, path: "../bot_army_library_runtime", override: true},
      {:jason, "~> 1.4"},
      {:logger_json, "~> 5.1"},
      {:elixir_uuid, "~> 1.2"},
      {:bandit, "~> 1.0"},
      {:plug, "~> 1.14"},

      # Development/Test
      {:ex_doc, "~> 0.30", only: :dev, runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:mox, "~> 1.0", only: :test},
      {:excoveralls, "~> 0.17", only: :test}
    ]
  end
end
