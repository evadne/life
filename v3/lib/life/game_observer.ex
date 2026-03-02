defmodule Life.GameObserver do
  alias Life.GameServer

  def start_link(options) do
    GenServer.start_link(__MODULE__, options)
  end

  @impl GenServer
  def init(game_id) do
    {:ok, game_id, {:continue, :init}}
  end

  @impl GenServer
  def handle_continue(:init, game_id) do
    name = GameServer.name(game_id)
    {:via, Registry, {registry_module, registry_name}} = name
    [{pid, _}] = Registry.lookup(registry_module, registry_name)
    :ok = GenServer.call(name, :subscribe)
    {:noreply, game_id}
  end

  def handle_info({:game, game_id, statuses}, game_id) do
    :ok = print(statuses)
    {:noreply, game_id}
  end

  defp print(statuses, options \\ []) do
    key_fun = fn {{_, y}, c} ->
      y
    end

    value_fun = fn
      {_, :alive} -> "██"
      {_, :dead} -> "░░"
    end

    row_fun = fn {_, values} ->
      Enum.join(values)
    end

    print_fun = fn rows ->
      IO.puts([
        IO.ANSI.clear(),
        Keyword.get(options, :prefix, ""),
        "\n",
        Enum.intersperse(rows, "\n"),
        "\n",
        Keyword.get(options, :suffix, ""),
        "\n"
      ])
    end

    statuses
    |> Enum.sort()
    |> Enum.group_by(key_fun, value_fun)
    |> Enum.map(row_fun)
    |> print_fun.()

    :ok
  end
end
