import { describe, expect, it } from "vitest";

import { mapPrintifyProduct } from "../lib/printify-catalog.ts";

describe("Printify catalog mapping", () => {
  it("resolves option IDs from keyed variant options to their titles", () => {
    const mapped = mapPrintifyProduct(
      {
        id: "shirt-123",
        title: "Test Shirt",
        visible: true,
        options: [
          {
            name: "Bella + Canvas Colors",
            type: "color",
            values: [{ id: 13, title: "White" }],
          },
          {
            name: "Clothing sizes",
            type: "size",
            values: [{ id: 874, title: "L" }],
          },
        ],
        variants: [
          {
            id: 1001,
            price: 2500,
            is_enabled: true,
            options: { color: "13", size: "874" },
          },
        ],
      },
      "USD",
    );

    expect(mapped.document.variantMatrix).toEqual([
      {
        variantKey: "L",
        color: "White",
        colorHex: "#FFFFFF",
        size: "L",
        printifyVariantId: 1001,
        unitAmount: 2500,
        priceCents: 2500,
      },
    ]);
  });

  it("maps shirt color IDs to names and preserves available XS and M sizes", () => {
    const mapped = mapPrintifyProduct(
      {
        id: "shirt-with-size-range",
        title: "Test Shirt",
        visible: true,
        options: [
          {
            name: "Color",
            type: "color",
            values: [
              { id: 13, title: "White" },
              { id: 15, title: "Black" },
            ],
          },
          {
            name: "Size",
            type: "size",
            values: [
              { id: 874, title: "XS" },
              { id: 875, title: "M" },
            ],
          },
        ],
        variants: [
          { id: 1101, price: 2500, options: { color: "13", size: "874" } },
          { id: 1102, price: 2600, options: { color: "13", size: "875" } },
          { id: 1103, price: 2500, options: { color: "15", size: "875" } },
        ],
      },
      "USD",
    );

    expect(mapped.document.active).toBe(true);
    expect(mapped.document.variantMatrix.map(({ color, size }) => [color, size])).toEqual([
      ["White", "XS"],
      ["White", "M"],
      ["Black", "M"],
    ]);
  });

  it("maps variant titles with either size-first or color-first ordering", () => {
    const mapped = mapPrintifyProduct(
      {
        id: "shirt-with-title-options",
        title: "Test Shirt",
        visible: true,
        variants: [
          { id: 1151, title: "XS / White", price: 2500 },
          { id: 1152, title: "M / Black", price: 2500 },
          { id: 1153, title: "White / S", price: 2500 },
          { id: 1154, title: "Navy / 2XL", price: 2500 },
        ],
      },
      "USD",
    );

    expect(mapped.document.active).toBe(true);
    expect(mapped.document.variantMatrix.map(({ color, size }) => [color, size])).toEqual([
      ["White", "XS"],
      ["Black", "M"],
      ["White", "S"],
      ["Navy", "2XL"],
    ]);
  });

  it("maps known color names and leaves unknown colors unmapped", () => {
    const mapped = mapPrintifyProduct(
      {
        id: "shirt-with-color-swatches",
        title: "Test Shirt",
        visible: true,
        variants: [
          { id: 1161, title: "Graphite Heather / M", price: 2500 },
          { id: 1162, title: "Maroon / M", price: 2500 },
          { id: 1163, title: "Sage / M", price: 2500 },
          { id: 1164, title: "Coral Silk / M", price: 2500 },
          { id: 1165, title: "Ice Grey / M", price: 2500 },
          { id: 1166, title: "Navy / M", price: 2500 },
          { id: 1167, title: "Heather Blue / M", price: 2500 },
          { id: 1168, title: "Unlisted Color / M", price: 2500 },
        ],
      },
      "USD",
    );

    expect(mapped.document.variantMatrix.map(({ color, colorHex }) => [color, colorHex])).toEqual([
      ["Graphite Heather", "#54565B"],
      ["Maroon", "#5C2331"],
      ["Sage", "#9CAF88"],
      ["Coral Silk", "#F88379"],
      ["Ice Grey", "#D3D3D3"],
      ["Navy", "#1A2421"],
      ["Heather Blue", "#3887C7"],
      ["Unlisted Color", null],
    ]);
    expect(mapped.document.colors[mapped.document.colors.length - 1]).toEqual({
      name: "Unlisted Color",
      hex: null,
      images: [],
    });
  });

  it("groups product images by their Printify variant color", () => {
    const mapped = mapPrintifyProduct(
      {
        id: "shirt-with-color-images",
        title: "Test Shirt",
        visible: true,
        options: [
          {
            name: "Color",
            type: "color",
            values: [
              { id: 13, title: "Black" },
              { id: 15, title: "White" },
            ],
          },
          {
            name: "Size",
            type: "size",
            values: [{ id: 874, title: "M" }],
          },
        ],
        images: [
          { src: "https://images.example.com/black-front.jpg", variant_ids: [1201] },
          { src: "https://images.example.com/black-back.jpg", variant_ids: [1201] },
          { src: "https://images.example.com/white-front.jpg", variant_ids: [1202] },
        ],
        variants: [
          { id: 1201, price: 2500, options: { color: "13", size: "874" } },
          { id: 1202, price: 2500, options: { color: "15", size: "874" } },
        ],
      },
      "USD",
    );

    expect(mapped.document.variantImages).toEqual({
      Black: [
        "https://images.example.com/black-front.jpg",
        "https://images.example.com/black-back.jpg",
      ],
      White: ["https://images.example.com/white-front.jpg"],
    });
    expect(mapped.document.colors).toEqual([
      {
        name: "Black",
        hex: "#000000",
        images: [
          "https://images.example.com/black-front.jpg",
          "https://images.example.com/black-back.jpg",
        ],
      },
      {
        name: "White",
        hex: "#FFFFFF",
        images: ["https://images.example.com/white-front.jpg"],
      },
    ]);
  });

  it("does not expose unresolved numeric option IDs as customer-facing labels", () => {
    const mapped = mapPrintifyProduct(
      {
        id: "shirt-with-unmapped-options",
        title: "Test Shirt",
        visible: true,
        options: [
          { name: "Color", type: "color", values: [] },
          { name: "Size", type: "size", values: [] },
        ],
        variants: [{ id: 1201, price: 2500, options: { color: "13", size: "874" } }],
      },
      "USD",
    );

    expect(mapped.document.active).toBe(false);
    expect(mapped.document.variantMatrix[0]).toMatchObject({
      color: null,
      size: null,
    });
    expect(mapped.warnings.join(" ")).toContain("unresolved option IDs");
  });
});
