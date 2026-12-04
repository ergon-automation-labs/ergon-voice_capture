defmodule BotArmyVoiceCapture.Language do
  @moduledoc """
  What language a request is in, and whether the loaded model can answer it.

  This is policy, not plumbing: it needs no model, no port and no process, so it is the
  part of the transcription path that can be checked without a machine that can hear.

  Two rules, and both exist because of a real failure:

    * **Absent means English**, because every caller before language was a parameter sent
      nothing and meant English. `"auto"`, `"*"` and `""` mean "let the model decide" and
      become `nil` — the only honest value when nobody knows what the clip is in.

    * **An English-only model refuses other languages by name.** `medium.en` was not
      trained on Greek; asked anyway it returns confident English-shaped nonsense, which is
      worse than an error because the caller cannot tell it apart from a bad attempt.

  A region tag is trimmed to its primary subtag: whisper validates codes against its own
  list and refuses `el-GR`, so `el_GR` is cleaned up at the boundary rather than at the
  model call.
  """

  @auto ~w(auto *)
  @not_languages ~w(none null)

  @doc """
  The code to send to whisper: a primary subtag, `"en"` for absent, `nil` for auto-detect.
  """
  @spec normalize(nil | String.t() | term()) :: String.t() | nil
  def normalize(nil), do: "en"
  def normalize(""), do: "en"

  def normalize(language) when is_binary(language) do
    case language |> String.trim() |> String.downcase() do
      "" -> "en"
      code -> if code in @auto or code in @not_languages, do: nil, else: primary_subtag(code)
    end
  end

  def normalize(_other), do: "en"

  @doc """
  Whether this model can transcribe this language at all.

  A multilingual model accepts any code; whisper itself rejects the ones it does not know.

  `nil` (auto-detect) is refused by an English-only model too, because auto-detect is a
  promise to *name* the language, and a model that has never heard Greek can only promise
  English.
  """
  @spec supported?(String.t() | nil, String.t() | nil) :: boolean()
  def supported?(model, language), do: language == "en" or not english_only?(model)

  @spec english_only?(String.t() | nil) :: boolean()
  def english_only?(model) when is_binary(model) do
    String.ends_with?(String.downcase(model), ".en")
  end

  def english_only?(_model), do: false

  defp primary_subtag(code), do: code |> String.split(["-", "_"]) |> hd()
end
