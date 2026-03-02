defmodule Life.Game do
  @type t :: %__MODULE__{}

  use Ecto.Schema

  schema "game" do
    field :width, :integer
    field :height, :integer
    field :status, :string
  end
end
