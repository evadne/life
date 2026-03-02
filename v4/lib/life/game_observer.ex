defmodule Life.GameObserver do
  alias Life.GameServer
  use GenServer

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
    :ok = GenServer.call(name, :subscribe)
    {:noreply, game_id}
  end

  @impl GenServer
  def handle_info({:game, game_id, statuses, metadata}, game_id) do
    :ok = print(statuses, suffix: "Duration: #{metadata[:duration]}µs")
    {:noreply, game_id}
  end

  defp print(statuses, options) do
    column_fun = fn
      true -> ["▓▓"]
      false -> [IO.ANSI.black(), "░░", IO.ANSI.reset()]
    end

    row_fun = fn {_, columns} ->
      columns
      |> Enum.sort_by(fn {{x, _}, _} -> x end)
      |> Enum.map(fn {{x, _}, v} -> column_fun.(v) end)
    end

    print_fun = fn rows ->
      IO.write([
        IO.ANSI.clear(),
        Keyword.get(options, :prefix, ""),
        "\n",
        Enum.intersperse(rows, "\n"),
        "\n",
        "\n",
        IO.ANSI.light_green(),
        Keyword.get(options, :suffix, ""),
        IO.ANSI.reset(),
        "\n",
        "\n"
      ])
    end

    statuses
    |> Enum.group_by(fn {{_, y}, _} -> y end)
    |> Enum.sort_by(fn {y, _} -> y end)
    |> Enum.map(row_fun)
    |> print_fun.()

    :ok
  end
end
