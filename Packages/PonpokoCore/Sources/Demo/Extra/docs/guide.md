# The guide to the sky

[[_TOC_]]

## The sky turns

Stars go around the pole once in 23 hours and 56 minutes[^day]. This is an hour of it, seen from the observatory:

![An hour at the observatory](tour.webp)

The same night as a film, and the chime that says the dome has closed:

![The night of 12 August](night.mp4)

![The dome closes](chime.m4a)

## How bright is a star

A star of magnitude *m* gives 10<sup>−0.4m</sup> of the light of Vega, and a wet lens of H<sub>2</sub>O takes some away. The names are drawn in `#8fb7ff`, the planets in `#ffd27a` and the horizon in `HSL(250, 35%, 22%)`.

```json:table
{
  "fields": [{"key": "star", "label": "Star"}, {"key": "m", "label": "Magnitude"}, {"key": "far", "label": "Light years"}],
  "items": [{"star": "Sirius", "m": -1.46, "far": 8.6}, {"star": "Vega", "m": 0.03, "far": 25}, {"star": "Polaris", "m": 1.98, "far": 433}]
}
```

### What changed in 3.2

The limit is {- magnitude 6 -} {+ magnitude 6.5 +}, as far as an eye sees from a mountain :telescope-sky:

## How a picture is made

```plantuml
Phone -> Compass: where am I pointed?
Compass --> Phone: azimuth, height
Phone -> Catalog: stars in view
Catalog --> Phone: 1 204 stars
```

The colours are explained in [How bright is a star](#how-bright-is-a-star).

[^day]: A day is four minutes longer, because the Earth also goes around the Sun. That is why the **summer** sky isn't the winter one.
