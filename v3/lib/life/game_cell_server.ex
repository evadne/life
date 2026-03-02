defmodule Life.GameCellServer do
  use GenServer
  alias Life.GameServer

  def name(game_id, position) do
    {:via, Registry, {Life.Registry, {:game_cell, game_id, position}}}
  end

  def start_link(options) do
    {:ok, game_id} = Keyword.fetch(options, :game_id)
    {:ok, position} = Keyword.fetch(options, :position)
    GenServer.start_link(__MODULE__, options, name: name(game_id, position))
  end

  @impl GenServer
  def init(options) do
    {:ok, build_state(options)}
  end

  @impl GenServer
  def handle_cast(:prepare, state) do
    _ = Enum.each(state.neighbours, &notify_neighbour(&1, state))
    {:noreply, state}
  end

  @impl GenServer
  def handle_cast(:commit, state) do
    state = %{state | status: build_status(state), neighbour_statuses: %{}}
    :ok = notify_parent(:committed, state)
    {:noreply, state}
  end

  def handle_cast(:inspect, state) do
    :ok = notify_parent(:inspected, state.status, state)
    {:noreply, state}
  end

  @impl GenServer
  def handle_cast({:internal, :observe, neighbour_position, neighbour_status}, state) do
    neighbour_statuses = Map.put(state.neighbour_statuses, neighbour_position, neighbour_status)
    neighbours_count_responded = map_size(neighbour_statuses)
    neighbours_count_total = length(state.neighbours)
    state = %{state | neighbour_statuses: neighbour_statuses}

    if neighbours_count_responded == neighbours_count_total do
      :ok = notify_parent(:prepared, state)
    end

    {:noreply, state}
  end

  defp notify_neighbour(position, state) do
    neighbour_name = name(state.game_id, position)
    message = {:internal, :observe, state.position, state.status}
    GenServer.cast(neighbour_name, message)
  end

  defp notify_parent(message, state) do
    {:via, Registry, {registry, name}} = GameServer.name(state.game_id)
    [{pid, _}] = Registry.lookup(registry, name)
    _ = Process.send(pid, {message, state.position}, [])
    :ok
  end

  defp notify_parent(message, payload, state) do
    {:via, Registry, {registry, name}} = GameServer.name(state.game_id)
    [{pid, _}] = Registry.lookup(registry, name)
    _ = Process.send(pid, {message, state.position, payload}, [])
    :ok
  end

  defmodule State do
    @type size :: {non_neg_integer(), non_neg_integer()}
    @type position :: {non_neg_integer(), non_neg_integer()}
    @type status :: :alive | :dead

    @type t :: %__MODULE__{
            game_id: reference(),
            size: size,
            position: position,
            status: :alive | :dead,
            neighbours: [position],
            neighbour_statuses: %{
              required(position) => :alive | :dead
            }
          }

    @enforce_keys ~w(game_id size position status neighbours neighbour_statuses)a
    defstruct game_id: nil,
              size: nil,
              position: nil,
              status: nil,
              neighbours: [],
              neighbour_statuses: nil
  end

  defp build_state(options) do
    {:ok, game_id} = Keyword.fetch(options, :game_id)
    {:ok, {width, height} = size} = Keyword.fetch(options, :size)
    {:ok, {x, y} = position} = Keyword.fetch(options, :position)

    %State{
      game_id: game_id,
      size: size,
      position: position,
      status: Enum.random(~w(alive dead)a),
      neighbours: Enum.uniq(build_neighbours(width, height, x, y)),
      neighbour_statuses: %{}
    }
  end

  defp build_neighbours(w, h, x, y) do
    for {dx, dy} <- for(dx <- [-1, 0, 1], dy <- [-1, 0, 1], do: {dx, dy}) -- [{0, 0}] do
      {rem(w + x + dx, w), rem(h + y + dy, h)}
    end
  end

  defp build_status(state) do
    case {state.status, count_alive_neighbours(state)} do
      {:alive, 2} -> :alive
      {:alive, 3} -> :alive
      {:alive, _} -> :dead
      {:dead, 3} -> :alive
      {:dead, _} -> :dead
    end
  end

  defp count_alive_neighbours(state) do
    for {_, :alive} <- state.neighbour_statuses, reduce: 0 do
      x -> x + 1
    end
  end
end
