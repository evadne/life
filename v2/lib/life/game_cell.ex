defmodule Life.GameCell do
  @type t :: %__MODULE__{}

  use Ecto.Schema
  import Ecto.Changeset

  schema "game_cell" do
    field :game_id, :integer
    field :position, {:array, :integer}
    field :status, :string
  end

  def update_changeset(model, params) do
    model
    |> cast(params, ~w(status)a)
    |> validate_inclusion(:status, ~w(alive dead))
  end
end
