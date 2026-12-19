# pixelgischt-games

Games for [pixelgischt](https://github.com/deepestcyber/pixelgischt), written
in Luau. Each game lives in its own directory with a `pixelgischt.toml` at
its root; how a game is written is described in pixelgischt's
`docs/games/interface.md`.

A captain with harbour loads a game from GitHub by its reference,
`deepestcyber/pixelgischt-games/DIRECTORY@main`, for instance
`deepestcyber/pixelgischt-games/texils@main`.

## Games

- [texils](texils/): falling blocks in the dark. A lantern falls with each
  piece and stays in it, dimming, for the two pieces after.

## Trying a game locally

From a pixelgischt checkout, with the binaries built:

```sh
target/release/shipyard ../pixelgischt-games/texils
```

or, without phones:

```sh
target/release/drydock --headless --fog 1 &
target/release/captain --game ../pixelgischt-games/texils &
target/release/sailor --captain 127.0.0.1:1339 --plain &
../pixelgischt-games/texils/play.sh
```

Images are drawn by each game's `draw.py`; run `python3 draw.py` in the
game's directory after changing it.
