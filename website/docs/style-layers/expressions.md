---
title: 'Expressions'
description: 'Typed style expressions for filters, data-driven and zoom-dependent styling.'
icon: lucide/function-square
weight: 101
---

# Expressions

Every property of a style layer is an `Expression<T>`, where `T` is the Dart
type it evaluates to: `num`, `String`, `bool`, `Color`, `Offset`, a `List` or a
spec enum like `LineCap`. A constant is `.literal(x)`; anything else is computed
by the map from the feature, the zoom level and more. See the
[expressions of the style spec](https://maplibre.org/maplibre-style-spec/expressions/)
for what each one does.

<iframe class="ml-demo" src="../../../demo/#/style/expressions?embedded=true" title="The expressions example of the demo" loading="lazy" allow="fullscreen"></iframe>

```dart
final layer = CircleStyleLayer(
  id: 'quakes',
  sourceId: 'quakes',
  filter: .all([
    .greaterThan(.get('mag').asNumber(), .literal(5)),
    .has('place'),
  ]),
  radius: .interpolate(.exponential(2), .zoom(), {
    5: .literal(2),
    10: .literal(8),
  }),
  color: .match(
    .get('type'),
    {'major': const .literal(Color(0xFFFF0000))},
    fallback: const .literal(Color(0xFF888888)),
  ),
);
```

Dot shorthands need a parameter type to resolve against, so they don't work as
operands of an operator. Start with `Expression.` there:
`Expression.get('mag').asNumber() > .literal(5)`.

## Names

Spec names are kept, except where they clash with Dart keywords or members:

| Spec | Dart |
|---|---|
| `case` | `Expression.select([(test, output), …], fallback: …)` |
| `in` | `list.contains(item)`, `string.contains(substring)` |
| `let` / `var` | `Expression.withVariable(name, value, (v) => … v.use() …)` |
| `!` | `expression.not()` |
| `==`, `!=` | `Expression.equal(a, b)`, `Expression.notEqual(a, b)` |
| `>`, `<`, `>=`, `<=` | `Expression.greaterThan(a, b)` and so on, or the operators on number and string expressions |
| `+`, `-`, `*`, `/`, `%` | operators on number expressions; `+` on string expressions is `concat` |
| `^` | `base.pow(exponent)` |
| `typeof` | `expression.type()` |
| `string`, `number`, `boolean`, `object`, `array` | `asString()`, `asNumber()`, `asBoolean()`, `asObject()`, `asArray<E>()` |
| `to-string`, `to-number`, `to-boolean`, `to-color` | `convertToString()`, `convertToNumber()`, `convertToBoolean()`, `convertToColor()` |

Untyped values such as `.get('x')` are `Expression<Object?>`. Assert their type
before use with `asNumber()` and the like, or change only the static type with
`cast<R>()`.

`Expression.raw(['get', 'x'])` takes the JSON of the style spec, for anything
not covered.

## Evaluate an expression

`evaluate` computes an expression the way the map does, without a map: for
example for a legend that shows the color of a layer at the current zoom.

```dart
final color = await Expression.interpolate<Color>(.linear(), .zoom(), {
  0: .literal(const Color(0xff0000ff)),
  10: .literal(const Color(0xffff0000)),
}).evaluate(zoom: 5);

final big = await (Expression.get('population').asNumber() > .literal(50000))
    .evaluate(feature: feature);
```

It takes the zoom, a feature, its feature state, the global state, the
progress of `heatmap-density`, `line-progress` and `elevation`, the
images that `image` finds, and the camera that `pitch` reads. `within` and
`distance` read the feature from the tile at the zoom that holds its first
position, as the map does. Numbers, strings, booleans, colors, offsets and
lists of them read back as the type of the expression; use
`cast<Object?>()` for the JSON of anything else. An invalid expression, a
result of another type, an `int` result with a fraction or a missing input
throws an `ArgumentError`; a nullable type also takes a null result.

## Layers on the map

A layer you added, or one from `style.layers`, is its own controller. Its setters
update the map without waiting for it, in order, so an animation can call them
every frame. A change that the map rejects goes to `MapLibreLog`:

```dart
final line = style.layers.get<LineStyleLayer>('route')!;
line.width = const .literal(4);
line.visible = false;
line.width = null; // back to the default
await line.moveBelow('labels');
```

Getters return the value that is set or the default of the spec. A constant
reads back as a `Literal`:

```dart
if (line.width case Literal(:final value)) print(value);
```

Everything else reads back as an `Expression.raw`. Removing the layer or loading
a new style detaches the object; its setters then only change the object.

A property with a transition has a typed one next to it, such as
`line.colorTransition = const StyleTransition(duration: Duration(seconds: 1))`.

To show several changes in one frame, use a batch. The callback must be
synchronous. Await the batch to wait until the map has made the changes, also
those of setters:

```dart
await style.batch(() {
  line.visible = true;
  style.layers.move('route', belowLayerId: 'labels');
});
```
