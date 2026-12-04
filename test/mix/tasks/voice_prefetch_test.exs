defmodule Mix.Tasks.Voice.PrefetchTest do
  use ExUnit.Case

  import ExUnit.CaptureIO

  alias Mix.Tasks.Voice.Prefetch

  test "a dry run says which model and which cache, and downloads nothing" do
    output =
      capture_io(fn -> Prefetch.run(["--dry-run", "--model", "large-v3"]) end)

    assert output =~ "large-v3"
    assert output =~ "cache:"
    refute output =~ "pulling"
  end

  test "a named directory is the one it reports" do
    output =
      capture_io(fn ->
        Prefetch.run(["--dry-run", "--model", "medium", "--dir", "/tmp/w"])
      end)

    assert output =~ "/tmp/w"
  end
end
