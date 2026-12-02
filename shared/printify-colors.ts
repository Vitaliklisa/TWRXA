const COLOR_HEX: Record<string, string> = {
  black: "#000000",
  white: "#FFFFFF",
  navy: "#1A2421",
  maroon: "#5C2331",
  sage: "#9CAF88",
  "coral silk": "#F88379",
  coral: "#F88379",
  "ice grey": "#D3D3D3",
  "ice gray": "#D3D3D3",
  grey: "#858A88",
  gray: "#858A88",
  "graphite heather": "#54565B",
  graphite: "#54565B",
  "dark heather": "#55565A",
  charcoal: "#36454F",
  "sport grey": "#A7A9AC",
  "sport gray": "#A7A9AC",
  "heather grey": "#8A8D8F",
  "heather gray": "#8A8D8F",
  "ash grey": "#D4D4D4",
  "ash gray": "#D4D4D4",
  cream: "#F5E9CE",
  ivory: "#F5E9CE",
  natural: "#E8DDC7",
  sand: "#D9CBB0",
  red: "#D62828",
  "cardinal red": "#A6192E",
  burgundy: "#6D1A36",
  blue: "#3887C7",
  "royal blue": "#2457A7",
  "light blue": "#9BC4E2",
  "forest green": "#275D38",
  "military green": "#586447",
  green: "#4E9A64",
  yellow: "#F2D34F",
  orange: "#E98236",
  pink: "#E98AA8",
  purple: "#8C5BB5",
  brown: "#795438",
};

function normalize(name: string) {
  return name
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, " ")
    .trim();
}

export function colorHex(name: string | null | undefined): string | null {
  if (!name) return null;
  const key = normalize(name);
  if (COLOR_HEX[key]) return COLOR_HEX[key];

  const stripped = key
    .replace(/\b(heather|silk|solid|vintage|blend|triblend|washed|wash|frost|melange)\b/g, " ")
    .replace(/\s+/g, " ")
    .trim();
  return COLOR_HEX[stripped] ?? null;
}
