# CitedFigures

Lets a model cite computed figures by name, and finds every number it wrote by itself.

A model writes Markdown around figures your code computed. It cites a figure by its name in double braces, `{{totals.adjusted_ebitda}}`, or `{{totals.revenue|short}}` for its short form. `CitedFigures.render/2` puts the figure's display form there when the page is drawn, so every number on the page is one you computed, and `CitedFigures.check/1` finds the numbers the model wrote by itself, which are never shown.

## Installation

```elixir
def deps do
  [
    {:cited_figures, github: "jamescarr/cited_figures", tag: "v0.1.0"}
  ]
end
```

## Usage

```elixir
figures = %{
  "totals.revenue" => %{"display" => "$1,709,612.40", "short" => "$1.71M"},
  "ratios.gross_margin" => %{"display" => "41.0%"}
}

get = &Map.get(figures, &1)

CitedFigures.render("Revenue was {{totals.revenue|short}} ({{ratios.gross_margin}}).", get)
#=> {:ok, "Revenue was $1.71M (41.0%)."}

CitedFigures.render("Revenue was {{totals.profit}}.", get)
#=> {:error, ["totals.profit"]}

CitedFigures.check("Revenue rose 12% to {{totals.revenue}}")
#=> ["12%"]
```

A figure is a map with the string keys `"display"` and, optionally, `"short"`. `render/2` takes a function from a name to a figure, or `nil`, so figures can live anywhere.

The numbers `check/1` finds are English-language ones: `$` as the currency sign, `%` as the percent sign, the suffixes `K`, `M`, `B`, `bn` and `x`, and English month names for the dates it skips. A year from 1990 to 2099 is not reported.

## License

Apache-2.0
