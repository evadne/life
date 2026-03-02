defmodule Life.GameGrain do
  alias Life.Repo
  alias Life.Game
  alias Life.GameCellGrain

  defmodule State do
    @type t :: %__MODULE__{
            id: term(),
            width: non_neg_integer(),
            height: non_neg_integer(),
            timer: :erleans_timer.timer() | nil,
            cells: [:erleans.grain_ref()]
          }

    defstruct id: nil,
              width: nil,
              height: nil,
              timer: nil,
              cells: []
  end

  @behaviour :erleans_grain

  @impl :erleans_grain
  def placement do
    :prefer_local
  end

  @impl :erleans_grain
  def state(game_id) do
    with %Game{} = game <- Repo.get(Game, game_id) do
      build_state(game)
    end
  end

  @impl :erleans_grain
  def handle_call(:start, from, %{timer: nil} = state) do
    {:ok, timer} = :erleans_timer.start(&handle_timer/2, nil, 1, 1)
    {:ok, %{state | timer: timer}, [{:reply, from, :ok}]}
  end

  @impl :erleans_grain
  def handle_call(:start, from, %{timer: _} = state) do
    {:ok, state, [{:reply, from, {:error, :already_started}}]}
  end

  @impl :erleans_grain
  def handle_call({:internal, :tick}, from, state) do
    # async_stream(state.cells, fn {_, cell} ->
    #   :ok = :erleans_grain.call(cell, :prepare)
    # end)
    #
    # async_stream(state.cells, fn {_, cell} ->
    #   :ok = :erleans_grain.call(cell, :commit)
    # end)

    {duration, _} =
      :timer.tc(fn ->
        async_stream(state.cells, fn {_, cell} ->
          :ok = :erleans_grain.call(cell, :prepare)
        end)

        async_stream(state.cells, fn {_, cell} ->
          :ok = :erleans_grain.call(cell, :commit)
        end)
      end)

    _ = print(state, suffix: "\nDuration: #{duration}µs")

    {:ok, state, [{:reply, from, :ok}]}
  end

  defp build_state(game) do
    %State{
      id: game.id,
      width: game.width,
      height: game.height,
      cells: build_cells(game.id, game.width, game.height)
    }
  end

  defp build_cells(game_id, width, height) do
    for x <- 0..(width - 1), y <- 0..(height - 1) do
      {{x, y}, :erleans.get_grain(GameCellGrain, {game_id, {x, y}})}
    end
  end

  defp handle_timer(grain_ref, _) do
    :erleans_grain.call(grain_ref, {:internal, :tick})
  end

  defp async_stream(enum, task_fun) do
    options = [
      max_concurrency: System.schedulers_online() * 1,
      timeout: :infinity
    ]

    enum
    |> Task.async_stream(task_fun, options)
    |> Enum.to_list()
  end

  defp print(state, options \\ []) do
    key_fun = fn {{_, y}, c} ->
      y
    end

    value_fun = fn {_, c} ->
      case :erleans_grain.call(c, {:inspect, :status_current}) do
        {:ok, :alive} -> "██"
        {:ok, :dead} -> "░░"
      end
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

    state.cells
    |> Enum.sort()
    |> Enum.group_by(key_fun, value_fun)
    |> Enum.map(row_fun)
    |> print_fun.()
  end
end
