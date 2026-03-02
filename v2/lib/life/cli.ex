defmodule Life.CLI do
  def start do
    {:ok, game} = Life.create()
    grain = :erleans.get_grain(Life.GameGrain, game.id)
    :erleans_grain.call(grain, :start, :infinity)
  end
end
