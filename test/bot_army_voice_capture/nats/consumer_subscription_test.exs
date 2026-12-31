defmodule BotArmyVoiceCapture.NATS.ConsumerSubscriptionTest do
  use ExUnit.Case, async: true

  alias BotArmyVoiceCapture.NATS.Consumer

  # Measured on the live bus 2026-12-31: one connection held `voice.transcribe` twice
  # (sids 2 and 14, 69 messages each). Every take was transcribed twice, so every
  # downstream effect happened twice. The cause was `:connect` re-entering itself:
  # `Connection.subscribe_to_status/0` sends `{:nats, :connected}` back to this process,
  # and that handler jumps to `{:continue, :connect}` again.

  describe "subscription guard" do
    test "a process that already holds subscriptions does not subscribe again" do
      state = %{subscriptions: [:a_sub], conn: :a_conn, opts: []}

      # No NATS process is running in this test: if the guard were missing, this call
      # would reach `GenServer.call(Connection, :get_connection)` and exit.
      assert {:noreply, ^state} = Consumer.handle_continue(:connect, state)
    end

    test "a disconnect empties the subscriptions, so the next connect resubscribes" do
      state = %{subscriptions: [:a_sub, :another_sub], conn: :a_conn, opts: []}

      assert {:noreply, %{subscriptions: []}} =
               Consumer.handle_info({:nats, :disconnected}, state)
    end

    test "a duplicate :connected status does not grow the subscription list" do
      state = %{subscriptions: [:a_sub], conn: :a_conn, opts: []}

      {:noreply, after_one} = Consumer.handle_continue(:connect, state)
      {:noreply, after_two} = Consumer.handle_continue(:connect, after_one)

      assert length(after_two.subscriptions) == 1
    end
  end
end
