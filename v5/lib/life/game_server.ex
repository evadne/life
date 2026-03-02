defmodule Life.GameServer do
  use GenServer
  alias Life.Game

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

  @impl GenServer
  def handle_call(:start, _, state) do
    case start_timer(state) do
      {:ok, state} -> {:reply, :ok, state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call(:stop, _, state) do
    case stop_timer(state) do
      {:ok, state} -> {:reply, :ok, state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:get, key}, _, state) do
    case Map.fetch(state, key) do
      {:ok, value} -> {:reply, {:ok, value}, state}
      :error -> {:reply, {:error, :not_found}, state}
    end
  end

  def handle_call({:resize, width, height}, _, state) do
    {:reply, :ok, %{state | game: Game.build(width, height)}}
  end

  @impl GenServer
  def handle_call(:subscribe, {pid, _}, state) do
    reference = Process.monitor(pid)
    subscribers = Map.update(state.subscribers, pid, [], &[reference | &1])
    {:reply, :ok, %{state | subscribers: subscribers}}
  end

  @impl GenServer
  def handle_info({:DOWN, _, :process, pid, _}, state) do
    subscribers = Map.delete(state.subscribers, pid)
    {:noreply, %{state | subscribers: subscribers}}
  end

  @impl GenServer
  def handle_info(:tick, %{timer: nil} = state) do
    {duration, state} = :timer.tc(fn -> %{state | game: Game.iterate(state.game)} end)
    :ok = broadcast([duration: duration], state)
    {:noreply, state}
  end

  @impl GenServer
  def handle_info(:tick, state) do
    {:ok, state} = stop_timer(state)
    :ok = consume_ticks()
    {duration, state} = :timer.tc(fn -> %{state | game: Game.iterate(state.game)} end)
    :ok = broadcast([duration: duration], state)
    {:ok, state} = start_timer(state)
    {:noreply, state}
  end

  defp consume_ticks do
    receive do
      :tick -> consume_ticks()
    after
      0 -> :ok
    end
  end

  defmodule State do
    @type t :: %__MODULE__{
            game_id: reference(),
            game: Game.t(),
            timer: :timer.tref(),
            subscribers: %{required(pid) => nonempty_list(reference())}
          }

    defstruct game_id: nil, game: nil, timer: nil, subscribers: %{}
  end

  defp build_state(options) do
    {:ok, width} = Keyword.fetch(options, :width)
    {:ok, height} = Keyword.fetch(options, :height)
    %State{game_id: make_ref(), game: Game.build(width, height)}
  end

  defp start_timer(%{timer: nil} = state) do
    {:ok, timer} = :timer.send_after(50, self(), :tick)
    {:ok, %{state | timer: timer}}
  end

  defp start_timer(_state) do
    {:error, :already_started}
  end

  defp stop_timer(%{timer: nil} = _state) do
    {:error, :not_started}
  end

  defp stop_timer(%{timer: timer} = state) do
    {:ok, :cancel} = :timer.cancel(timer)
    {:ok, %{state | timer: nil}}
  end

  defp broadcast(metadata, state) do
    message = {:game, state.game_id, state.game.cells, metadata}

    for {pid, _} <- state.subscribers do
      _ = Process.send(pid, message, [])
    end

    :ok
  end
end
