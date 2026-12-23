defmodule CitedFiguresTest do
  use ExUnit.Case, async: true

  @figures %{
    "totals.revenue" => %{"display" => "$1,709,612.40", "short" => "$1.71M"},
    "totals.adjusted_ebitda" => %{"display" => "$320.00", "short" => nil},
    "ratios.gross_margin" => %{"display" => "41.0%"}
  }

  defp get(name), do: @figures[name]

  test "a cited figure becomes its display form, or its short form" do
    assert CitedFigures.render(
             "Adjusted EBITDA was {{totals.adjusted_ebitda}} on {{totals.revenue|short}} of revenue ({{ratios.gross_margin}}).",
             &get/1
           ) ==
             {:ok, "Adjusted EBITDA was $320.00 on $1.71M of revenue (41.0%)."}
  end

  test "a figure with no short form reads in its display form" do
    assert CitedFigures.render("{{ratios.gross_margin|short}}", &get/1) == {:ok, "41.0%"}
  end

  test "names the figures do not have are listed once each, in order, and nothing is rendered" do
    assert CitedFigures.render(
             "{{totals.revenue}} {{totals.profit}} {{ratios.nothing}} {{totals.profit}} {{totals}}",
             &get/1
           ) == {:error, ["totals.profit", "ratios.nothing", "totals"]}
  end

  test "text without a citation is left as it is, and no body renders as nothing" do
    assert CitedFigures.render("Margins were fine.", &get/1) == {:ok, "Margins were fine."}
    assert CitedFigures.render(nil, &get/1) == {:ok, ""}
  end

  describe "check/1" do
    test "lists what the commentary states by itself, with sign and unit, in order and once" do
      text =
        "Revenue was {{totals.revenue}} in 2025 with a 78% gross margin, up from {{ratios.gross_margin}}, " <>
          "over twelve months. Margins fell -3.5%, to $1.2M, then 78% again, across 12 jobs at 3x."

      assert CitedFigures.check(text) == ["78%", "-3.5%", "$1.2M", "12", "3x"]
    end

    test "a figure written as a citation is not a number of the model's own" do
      assert CitedFigures.check("{{by_year.2025.ebitda}} and {{totals.revenue|short}}.") == []
      assert CitedFigures.check("Margins were fine.") == []
      assert CitedFigures.check(nil) == []
    end

    test "a year, a date and the number that starts a list item or a heading are not figures" do
      text = """
      # 1 Summary

      ## 2. What drives the margin

      1. Sales rose in 2024 and 1999.
      2) The deal closed on Nov 16, 2025, after 2025-11-16 and 16 Nov 2025.
      - 3. Payroll moved on March 3rd.
      """

      assert CitedFigures.check(text) == []
    end

    test "a number inside a sentence or a list item is still found" do
      assert CitedFigures.check("1. Sales rose 12 percent.\n\nThere were 2,400 invoices in 2025.") ==
               ["12", "2,400"]

      assert CitedFigures.check("The year 2100 and 1989 are not years the books cover.") ==
               ["2100", "1989"]
    end
  end

  test "cited/1 lists the names a text cites, once each, in order, without their short form" do
    assert CitedFigures.cited(
             "{{totals.revenue|short}} and {{ ratios.gross_margin }}, then {{totals.revenue}} and {{totals.ebitda}}."
           ) == ["totals.revenue", "ratios.gross_margin", "totals.ebitda"]

    assert CitedFigures.cited("Margins were fine.") == []
    assert CitedFigures.cited(nil) == []
  end
end
