defmodule BotArmyVoiceCapture.LanguageTest do
  use ExUnit.Case, async: true

  alias BotArmyVoiceCapture.Language

  describe "normalize_language/1" do
    test "absent means English, because that is what every caller did before" do
      assert Language.normalize(nil) == "en"
      assert Language.normalize("") == "en"
      assert Language.normalize("   ") == "en"
    end

    test "a region tag is trimmed to its primary subtag" do
      assert Language.normalize("el-GR") == "el"
      assert Language.normalize("el_GR") == "el"
      assert Language.normalize("TL-ph") == "tl"
      assert Language.normalize("EN") == "en"
    end

    test "auto means nil, not the string" do
      assert Language.normalize("auto") == nil
      assert Language.normalize("*") == nil
      assert Language.normalize("AUTO") == nil
    end
  end

  describe "language_ok?/2" do
    test "an English-only model refuses every other language" do
      refute Language.supported?("medium.en", "el")
      refute Language.supported?("small.en", "tl")
      refute Language.supported?("medium.en", nil), "auto-detect promises the language's name"
    end

    test "an English-only model still does English" do
      assert Language.supported?("medium.en", "en")
    end

    test "a multilingual model takes the languages this household speaks" do
      for model <- ["large-v3", "large-v3-turbo", "medium", "small"] do
        assert Language.supported?(model, "en"), "#{model} refused en"
        assert Language.supported?(model, "el"), "#{model} refused el"
        assert Language.supported?(model, "tl"), "#{model} refused tl"
      end
    end

    test "case in the model name does not decide whether it is English-only" do
      refute Language.supported?("Medium.EN", "el")
    end
  end
end
