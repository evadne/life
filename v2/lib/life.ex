defmodule Life do
  def create do
    create(48, 24)
  end

  def create(width, height) do
    game = %Life.Game{width: width, height: height}
    {:ok, game} = Life.Repo.insert(game)

    for x <- 0..(width - 1), y <- 0..(height - 1) do
      status = Enum.random(~w(alive dead))
      cell = %Life.GameCell{game_id: game.id, position: [x, y], status: status}
      {:ok, _} = Life.Repo.insert(cell)
    end

    {:ok, game}
  end
end
