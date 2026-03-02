defmodule Life.GameServer do
  use GenServer
  import Life.Helpers
  alias Life.GameCellServer

  def name(game_id) do
    {:via, Registry, {Life.Registry, {:game, game_id}}}
  end

  def start_link(options) do
    GenServer.start_link(__MODULE__, options)
  end

  @impl GenServer
  def init(options) do
    {:ok, build_state(options), {:continue, :init}}
  end

  @impl GenServer
  def handle_continue(:init, state) do
    {:via, Registry, {registry, name}} = name(state.game_id)
    {:ok, _} = Registry.register(registry, name, nil)
    {:noreply, state}
  end

  def handle_call(:start, _, %{timer: nil} = state) do
    timer = :timer.send_interval(10, self(), :tick)
    {:reply, :ok, %{state | timer: timer}}
  end

  def handle_call(:start, _, state) do
    {:reply, {:error, :already_started}, state}
  end

  def handle_call(:stop, _, %{timer: nil} = state) do
    {:reply, {:error, :not_started}, state}
  end

  def handle_call(:stop, _, %{timer: timer} = state) do
    {:ok, :cancel} = :timer.cancel(timer)
    {:reply, :ok, %{state | timer: timer}}
  end

  def handle_call({:get, key}, _, state) do
    case Map.fetch(state, key) do
      {:ok, value} -> {:reply, {:ok, value}, state}
      :error -> {:reply, {:error, :not_found}, state}
    end
  end

  def handle_call(:subscribe, {pid, _}, state) do
    reference = Process.monitor(pid)
    subscribers = Map.update(state.subscribers, pid, [], &[reference | &1])
    {:reply, :ok, %{state | subscribers: subscribers}}
  end

  def handle_info({:DOWN, _, :process, pid, _}, state) do
    subscribers = Map.delete(state.subscribers, pid)
    {:noreply, %{state | subscribers: subscribers}}
  end

  @impl GenServer
  def handle_info(:tick, state) do
    :ok = issue(state, :prepare)
    :ok = drain(state, :prepared)
    :ok = issue(state, :commit)
    :ok = drain(state, :committed)
    :ok = issue(state, :inspect)
    {:ok, statuses} = collect(state, :inspected)
    :ok = broadcast(statuses, state)
    {:noreply, state}
  end

  defmodule State do
    @type position :: {non_neg_integer(), non_neg_integer()}
    @type t :: %__MODULE__{
            game_id: reference(),
            cells: [{position, pid()}],
            timer: :timer.tref(),
            subscribers: %{required(pid) => nonempty_list(reference())}
          }

    defstruct game_id: nil, cells: [], timer: nil, subscribers: %{}
  end

  defp build_state(options) do
    game_id = make_ref()
    {:ok, width} = Keyword.fetch(options, :width)
    {:ok, height} = Keyword.fetch(options, :height)
    %State{game_id: game_id, cells: build_cells(game_id, width, height)}
  end

  defp build_cells(game_id, width, height) do
    for x <- 0..(width - 1), y <- 0..(height - 1) do
      options = [game_id: game_id, size: {width, height}, position: {x, y}]
      {:ok, pid} = GameCellServer.start_link(options)
      {{x, y}, pid}
    end
  end

  defp issue(state, command) do
    async_each(state.cells, fn {_, pid} ->
      :ok = GenServer.cast(pid, command)
    end)
  end

  defp drain(state, command) do
    drain(state, command, length(state.cells))
  end

  defp drain(_state, _command, 0) do
    :ok
  end

  defp drain(state, command, count) do
    receive do
      {^command, _key} -> drain(state, command, count - 1)
    end
  end

  defp collect(state, command) do
    collect(state, command, length(state.cells), [])
  end

  defp collect(_state, _command, 0, responses) do
    {:ok, responses}
  end

  defp collect(state, command, count, responses) do
    receive do
      {^command, key, value} -> collect(state, command, count - 1, [{key, value} | responses])
    end
  end

  defp broadcast(statuses, state) do
    message = {:game, state.game_id, Enum.sort(statuses)}

    for {pid, _} <- state.subscribers do
      _ = Process.send(pid, message, [])
    end

    :ok
  end
end
