defmodule Life.GameCellGrain do
  alias Life.Game
  alias Life.GameCell
  alias Life.Repo

  @type size :: {non_neg_integer(), non_neg_integer()}
  @type position :: {non_neg_integer(), non_neg_integer()}

  defmodule State do
    @type t :: %__MODULE__{
            game_id: term(),
            game_size: GameCellGrain.size(),
            game_cell: GameCell.t(),
            position: GameCellGrain.position(),
            status_current: :alive | :dead,
            status_upcoming: :alive | :dead | nil,
            neighbours: [GameCellGrain.position()],
            neighbours_count: non_neg_integer()
          }

    defstruct game_id: nil,
              game_size: {nil, nil},
              game_cell: nil,
              position: {nil, nil},
              status_current: :dead,
              status_upcoming: nil,
              neighbours: [],
              neighbours_count: 0
  end

  @behaviour :erleans_grain

  @impl :erleans_grain
  def placement do
    :prefer_local
  end

  @impl :erleans_grain
  def state({game_id, {x, y} = cell_position}) do
    with %Game{} = game <- Repo.get(Game, game_id),
         %GameCell{} = game_cell <- Repo.get_by(GameCell, game_id: game_id, position: [x, y]) do
      %State{
        game_id: game_id,
        game_size: {game.width, game.height},
        game_cell: game_cell,
        position: cell_position,
        status_current: String.to_existing_atom(game_cell.status),
        neighbours: build_neighbours(game, cell_position)
      }
    end
  end

  @impl :erleans_grain
  def handle_call({:inspect, key}, from, state) do
    {:ok, state, [{:reply, from, {:ok, Map.get(state, key)}}]}
  end

  @impl :erleans_grain
  def handle_call(:prepare, from, state) do
    {:ok, prepare(state), [{:reply, from, :ok}]}
  end

  @impl :erleans_grain
  def handle_call(:commit, from, state) do
    {:ok, commit(state), [{:reply, from, :ok}]}
  end

  defp prepare(state) do
    case {state.status_current, count_neighbours(state)} do
      {:alive, count} when count < 2 or count > 3 -> %{state | status_upcoming: :dead}
      {:alive, _} -> %{state | status_upcoming: :alive}
      {:dead, 3} -> %{state | status_upcoming: :alive}
      {:dead, _} -> %{state | status_upcoming: :dead}
    end
  end

  defp commit(state) do
    {:ok, game_cell} = update_game_cell(state.game_cell, state.status_upcoming)
    %{state | game_cell: game_cell, status_current: state.status_upcoming, status_upcoming: nil}
  end

  defp build_neighbours(%{id: id, width: w, height: h}, {x, y}) do
    for {dx, dy} <- for(dx <- [-1, 0, 1], dy <- [-1, 0, 1], do: {dx, dy}) -- [{0, 0}] do
      {rem(w + x + dx, w), rem(h + y + dy, h)}
    end
  end

  def count_neighbours(state) do
    {x, y} = state.position

    map_fun = fn {x, y} ->
      case Repo.get_by(GameCell, game_id: state.game_id, position: [x, y]) do
        %{status: "alive"} -> 1
        _ -> 0
      end
    end

    state.neighbours
    |> Enum.map(map_fun)
    |> Enum.sum()
  end

  defp update_game_cell(game_cell, status) do
    game_cell
    |> GameCell.update_changeset(%{status: to_string(status)})
    |> Repo.update()
  end
end
