defmodule CitedFigures do
  @moduledoc """
  Lets a model cite computed figures by name, and finds every number it wrote
  by itself.

  A model writes Markdown around figures your code computed. It cites a figure
  by its name in double braces, `{{totals.adjusted_ebitda}}`, or
  `{{totals.revenue|short}}` for its short form. `render/2` puts the figure's
  display form there when the page is drawn, so every number on the page is one
  you computed, and `check/1` finds the numbers the model wrote by itself, which
  are never shown.

  ## Usage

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

  A figure is a map with the string keys `"display"` and, optionally, `"short"`.
  `render/2` does not know where figures live: it takes a function from a name to
  a figure, or `nil`.

  ## What the regexes assume

  The numbers `check/1` finds are English-language ones: `$` as the currency
  sign, `%` as the percent sign, the suffixes `K`, `M`, `B`, `bn` and `x`, and
  English month names for the dates it skips. A year from 1990 to 2099 is not
  reported. Text in another language, another currency or another number format
  is not understood.
  """

  @citation ~r/\{\{\s*([A-Za-z0-9_.\-]+)\s*(?:\|\s*(short)\s*)?\}\}/

  @month "(?:Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|June?|July?|Aug(?:ust)?|Sep(?:t(?:ember)?)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)\\.?"

  # A date is not a figure: `Nov 16, 2025`, `Nov 16`, `16 Nov 2025`, `2025-11-16`.
  @dates [
    Regex.compile!("\\b#{@month}\\s+\\d{1,2}(?:st|nd|rd|th)?(?:,?\\s+(?:19|20)\\d\\d)?\\b"),
    Regex.compile!("\\b\\d{1,2}(?:st|nd|rd|th)?\\s+#{@month}(?:,?\\s+(?:19|20)\\d\\d)?\\b"),
    ~r/\b(?:19|20)\d\d-\d\d-\d\d\b/
  ]

  # The number that numbers a list item (`3.`, `3)`) or heads a heading.
  @numbering [
    ~r/^[ \t]*(?:[-*+>][ \t]+)?\d+[.)](?=[ \t])/m,
    ~r/^[ \t]{0,3}[#]{1,6}[ \t]+\d+[.)]?(?=[ \t])/m
  ]

  # A number with its sign and unit: `78%`, `-$1,200`, `$1.2M`, `12`, `3x`.
  @number ~r/(?:(?<![\w])[-+\x{2212}])?\$?\d+(?:,\d{3})*(?:\.\d+)?(?:\s?%|(?:[KkMmBb]|bn|x)\b)?/u

  @doc """
  What `markdown` states by itself: the fragments that carry a digit outside a
  `{{name}}`, in order and without repeats, each with its sign and unit (`78%`,
  `$1.2M`, `12`). Not reported: a year from 1990 to 2099, a date (`Nov 16, 2025`,
  `2025-11-16`), and the number that numbers a list item or a heading.
  """
  @spec check(String.t() | nil) :: [String.t()]
  def check(nil), do: []

  def check(markdown) when is_binary(markdown) do
    stripped =
      Enum.reduce(
        @numbering ++ @dates,
        Regex.replace(@citation, markdown, " "),
        &Regex.replace(&1, &2, " ")
      )

    @number
    |> Regex.scan(stripped)
    |> Enum.map(&(&1 |> hd() |> String.trim()))
    |> Enum.reject(&year?/1)
    |> Enum.uniq()
  end

  defp year?(fragment) do
    case Integer.parse(fragment) do
      {year, ""} -> year in 1990..2099
      _not_a_bare_year -> false
    end
  end

  @doc """
  The names `markdown` cites, in order and without repeats, without their
  `|short`: `"{{totals.revenue|short}} and {{totals.ebitda}}"` cites
  `["totals.revenue", "totals.ebitda"]`.
  """
  @spec cited(String.t() | nil) :: [String.t()]
  def cited(nil), do: []

  def cited(markdown) when is_binary(markdown) do
    @citation
    |> Regex.scan(markdown, capture: :all_but_first)
    |> Enum.map(&hd/1)
    |> Enum.uniq()
  end

  @typedoc "A figure as it is written: its display form and, when it has one, a short form."
  @type figure :: %{required(String.t()) => String.t() | nil}

  @doc """
  `markdown` with each `{{name}}` replaced by the figure's display form and each
  `{{name|short}}` by its short form (the display form for a figure that has no
  short one). `get` finds a figure by its name, or returns `nil`. `{:error, names}`
  lists, in order and without repeats, the names `get` does not find; nothing is
  rendered then.
  """
  @spec render(String.t() | nil, (String.t() -> figure() | nil)) ::
          {:ok, String.t()} | {:error, [String.t()]}
  def render(nil, _get), do: {:ok, ""}

  def render(markdown, get) when is_binary(markdown) and is_function(get, 1) do
    missing = markdown |> cited() |> Enum.reject(get)

    case missing do
      [] ->
        {:ok,
         Regex.replace(@citation, markdown, fn _whole, name, form ->
           figure = get.(name)
           if form == "short", do: figure["short"] || figure["display"], else: figure["display"]
         end)}

      names ->
        {:error, names}
    end
  end
end
