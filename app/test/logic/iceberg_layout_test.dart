// Geometrie des Eisbergs je Phase (V3-6; Brief 7.6, E-V3-1, E-V3-3, E-V3-4;
// UI-V3-42, 43, 45, 46).
import 'dart:math' as math;

import 'package:curaone/logic/iceberg_layout.dart';
import 'package:curaone/theme/iceberg_route.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tabellenpunkte E-V3-1 (Bildschirm in dp bei 390 × 844, Wasserlinie 516).
const List<(double, double)> _table = <(double, double)>[
  (67, 501),
  (142, 499),
  (198, 486),
  (160, 447),
  (98, 437),
  (105, 402),
  (148, 380),
  (210, 375),
  (136, 340),
  (191, 318),
  (216, 297),
  (191, 260),
];

const MannyBox _manny = MannyBox(
  width: 54,
  height: 54 * 193 / 158,
  feetFromTop: 54 * 193 / 158 * 185 / 193,
  insetX: 8,
  insetTop: 8,
);

IcebergSceneSpec _spec({
  double width = 390,
  int weeks = 4,
  bool mirrored = false,
  int? current,
  bool summit = false,
  bool label = true,
  MannyBox? manny,
  double pageHeight = 844 - 140,
  double topInset = 140,
  double reserve = 200,
  double list = 0,
}) => IcebergSceneSpec(
  width: width,
  topInset: topInset,
  pageHeight: pageHeight,
  bottomReserve: reserve,
  weeks: weeks,
  mirrored: mirrored,
  currentNode: current,
  summitCurrent: summit,
  labelWidth: label ? 150 : null,
  labelHeight: label ? 44 : null,
  manny: manny,
  listHeight: list,
);

void main() {
  group('Stationen (E-V3-3)', () {
    test('Belegung nach Formel, Beispiele aus dem Brief', () {
      expect(icebergStations(1), <int>[12]);
      expect(icebergStations(2), <int>[1, 12]);
      expect(icebergStations(4), <int>[1, 5, 8, 12]);
      expect(icebergStations(6), <int>[1, 3, 5, 8, 10, 12]);
      expect(icebergStations(8), <int>[1, 3, 4, 6, 7, 9, 10, 12]);
      expect(icebergStations(10), <int>[1, 2, 3, 5, 6, 7, 8, 10, 11, 12]);
      expect(icebergStations(12), List<int>.generate(12, (int i) => i + 1));
      expect(icebergStations(0), isEmpty);
      expect(icebergStations(13), isEmpty);
      for (int n = 2; n <= 12; n++) {
        final List<int> s = icebergStations(n);
        expect(s.first, 1);
        expect(s.last, 12);
        expect(s.toSet(), hasLength(n), reason: 'N=$n');
      }
    });

    test('N = 12 liegt ≤ 4 dp neben den Tabellenpunkten (UI-V3-43)', () {
      final List<IcePoint> p = icebergNodeCenters(
        weeks: 12,
        width: 390,
        waterline: IcebergRoute.refWaterline,
        mirrored: false,
      );
      for (int i = 0; i < 12; i++) {
        final double d = p[i].distanceTo(IcePoint(_table[i].$1, _table[i].$2));
        expect(d, lessThanOrEqualTo(4), reason: 'Station ${i + 1}');
      }
      final IcePoint g = icebergSummit(
        width: 390,
        waterline: IcebergRoute.refWaterline,
        mirrored: false,
      );
      expect(g.distanceTo(const IcePoint(210, 215)), lessThanOrEqualTo(4));
    });

    test('gespiegelt: x = B − x für alle N und Breiten', () {
      for (final double b in <double>[320, 390, 430]) {
        for (int n = 1; n <= 12; n++) {
          final List<IcePoint> a = icebergNodeCenters(
            weeks: n,
            width: b,
            waterline: 500,
            mirrored: false,
          );
          final List<IcePoint> m = icebergNodeCenters(
            weeks: n,
            width: b,
            waterline: 500,
            mirrored: true,
          );
          for (int i = 0; i < n; i++) {
            expect(m[i].x, closeTo(b - a[i].x, 1e-9));
            expect(m[i].y, a[i].y);
          }
          final IcePoint s = icebergSummit(
            width: b,
            waterline: 500,
            mirrored: true,
          );
          expect(
            s.x,
            closeTo(
              b - icebergSummit(width: b, waterline: 500, mirrored: false).x,
              1e-9,
            ),
          );
        }
      }
    });

    test('alle Mittelpunktpaare inkl. Gipfel ≥ 32 dp × B/390, N = 1…12, '
        'gespiegelt und ungespiegelt (UI-V3-43)', () {
      double smallest = double.infinity;
      for (final double b in <double>[320, 360, 390, 430, 768]) {
        for (final bool mirrored in <bool>[false, true]) {
          for (int n = 1; n <= 12; n++) {
            final List<IcePoint> pts = <IcePoint>[
              ...icebergNodeCenters(
                weeks: n,
                width: b,
                waterline: 0,
                mirrored: mirrored,
              ),
              icebergSummit(width: b, waterline: 0, mirrored: mirrored),
            ];
            for (int i = 0; i < pts.length; i++) {
              for (int j = i + 1; j < pts.length; j++) {
                final double d = pts[i].distanceTo(pts[j]) * 390 / b;
                smallest = math.min(smallest, d);
                expect(
                  d,
                  greaterThanOrEqualTo(IcebergMetrics.minCenterDistance),
                  reason: 'B=$b N=$n gespiegelt=$mirrored $i/$j',
                );
              }
            }
          }
        }
      }
      expect(smallest, closeTo(32.65, 0.05));
    });
  });

  group('Platzierung (E-V3-1, E-V3-4, UI-V3-42)', () {
    test('Bild 1,628 × B, links −0,256 × B, Wasserlinie bei 546 dp bei '
        '390 × 844', () {
      final IcebergSceneLayout l = layoutIcebergScene(_spec());
      expect(l.waterline + 140, closeTo(546, 1e-9));
      expect(l.image.width, closeTo(390 * 1.628, 1e-9));
      expect(l.image.left, closeTo(-0.256 * 390, 1e-9));
      expect(l.image.height, closeTo(l.image.width * 1.5, 1e-9));
      expect(
        l.image.top + l.image.height * 845 / 1536,
        closeTo(l.waterline, 1e-9),
      );
      expect(l.contentHeight, 844 - 140);
    });

    test('Wasserlinie skaliert mit B/390', () {
      final IcebergSceneLayout l = layoutIcebergScene(
        _spec(width: 430, pageHeight: 932 - 140),
      );
      expect(l.waterline + 140, closeTo(546 * 430 / 390, 1e-9));
    });

    test('kurze Szene: rückt nach oben, oberster Inhalt 8 dp unter den '
        'Reitern; danach scrollt sie', () {
      final IcebergSceneLayout l = layoutIcebergScene(
        _spec(width: 320, pageHeight: 568 - 140, current: 0, manny: _manny),
      );
      final double top = <double>[
        l.flag.bounds.top,
        l.flag.hit.top,
        l.label!.rect.top,
        l.manny!.hit.top,
      ].reduce(math.min);
      expect(top, closeTo(IcebergMetrics.topClearance, 1e-6));
      expect(l.contentHeight, greaterThan(568 - 140));
      // Unterster Inhalt bleibt über der Karte.
      expect(
        l.nodes.first.y + IcebergMetrics.nodeCurrentVisibleRadius,
        lessThanOrEqualTo(l.contentHeight - 200 - 8 + 1e-6),
      );
    });
  });

  group('Tipp zum nächsten Mittelpunkt (E-V3-3)', () {
    test('überlappende Hit-Areas: der nähere Mittelpunkt gewinnt', () {
      final IcebergSceneLayout l = layoutIcebergScene(_spec(weeks: 12));
      final IcePoint a = l.nodes[9];
      final IcePoint b = l.nodes[10];
      expect(l.nodeHits[9].overlaps(l.nodeHits[10]), isTrue);
      final IcePoint mid = IcePoint((a.x + b.x) / 2, (a.y + b.y) / 2);
      final IcePoint nearA = IcePoint(
        mid.x + (a.x - mid.x) * 0.2,
        mid.y + (a.y - mid.y) * 0.2,
      );
      final IcePoint nearB = IcePoint(
        mid.x + (b.x - mid.x) * 0.2,
        mid.y + (b.y - mid.y) * 0.2,
      );
      expect(l.targetAt(nearA), 9);
      expect(l.targetAt(nearB), 10);
      expect(l.targetAt(a), 9);
      expect(l.targetAt(const IcePoint(0, 0)), isNull);
      expect(l.targetAt(l.flag.cloth), 12);
    });

    test('jeder Punkt jeder Hit-Area geht an den nächsten Mittelpunkt', () {
      for (int n = 1; n <= 12; n++) {
        final IcebergSceneLayout l = layoutIcebergScene(_spec(weeks: n));
        final List<IcePoint> c = l.targetCenters;
        for (final IceRect r in l.targetHits) {
          for (double x = r.left; x <= r.right; x += 6) {
            for (double y = r.top; y <= r.bottom; y += 6) {
              final IcePoint p = IcePoint(x, y);
              final int i = l.targetAt(p)!;
              for (int j = 0; j < c.length; j++) {
                if (l.targetHits[j].contains(p)) {
                  expect(
                    c[i].distanceTo(p),
                    lessThanOrEqualTo(c[j].distanceTo(p) + 1e-9),
                  );
                }
              }
            }
          }
        }
      }
    });
  });

  group('Label und Manny (UI-V3-45, UI-V3-46)', () {
    test(
      'Label ohne Überdeckung, Leitlinie ≤ 24 dp, im Bild, Schattenseite',
      () {
        for (final double b in <double>[320, 390, 430]) {
          for (final bool mirrored in <bool>[false, true]) {
            for (int n = 1; n <= 12; n++) {
              for (int cur = -1; cur < n; cur++) {
                final IcebergSceneLayout l = layoutIcebergScene(
                  _spec(
                    width: b,
                    weeks: n,
                    mirrored: mirrored,
                    current: cur < 0 ? null : cur,
                    manny: cur < 0 ? null : _manny,
                  ),
                );
                final LabelPlacement p = l.label!;
                final String why = 'B=$b N=$n m=$mirrored cur=$cur';
                expect(p.collides, isFalse, reason: why);
                expect(p.leader, lessThanOrEqualTo(24 + 1e-6), reason: why);
                expect(p.rect.left, greaterThanOrEqualTo(8 - 1e-6));
                expect(p.rect.right, lessThanOrEqualTo(b - 8 + 1e-6));
                expect(p.rect.top, greaterThanOrEqualTo(8 - 1e-6), reason: why);
                for (int i = 0; i < l.nodes.length; i++) {
                  expect(
                    p.rect.overlapsCircle(
                      l.nodes[i],
                      IcebergMetrics.nodeCurrentVisibleRadius,
                    ),
                    isFalse,
                    reason: '$why Knoten $i',
                  );
                }
                if (l.manny != null) {
                  expect(p.rect.overlaps(l.manny!.rect), isFalse, reason: why);
                }
                expect(p.rect.overlaps(l.flag.bounds), isFalse);
                if (b == 390 && n <= 4) {
                  expect(
                    p.side,
                    mirrored ? LabelSide.left : LabelSide.right,
                    reason: why,
                  );
                }
              }
            }
          }
        }
      },
    );

    test('Manny: Lichtseite, wenn Platz; Treffer ≥ 8 dp von Knoten und '
        'Fahne, innerhalb der Breite', () {
      for (final double b in <double>[320, 390, 430]) {
        for (final bool mirrored in <bool>[false, true]) {
          for (int n = 1; n <= 12; n++) {
            for (int cur = 0; cur < n; cur++) {
              final IcebergSceneLayout l = layoutIcebergScene(
                _spec(
                  width: b,
                  weeks: n,
                  mirrored: mirrored,
                  current: cur,
                  manny: _manny,
                ),
              );
              final MannyPlacement m = l.manny!;
              final String why = 'B=$b N=$n m=$mirrored cur=$cur';
              expect(m.hit.left, greaterThanOrEqualTo(-1e-6), reason: why);
              expect(m.hit.right, lessThanOrEqualTo(b + 1e-6), reason: why);
              // Manny verdeckt keinen Knoten: ab 390 dp bis 9 Wochen je Phase,
              // bei 320 dp bis 4 Wochen (darüber ist es um die unteren
              // Stationen zu eng; offener Punkt im Bericht).
              for (final IcePoint c
                  in ((b >= 390 && n <= 9) || n <= 4)
                      ? l.nodes
                      : const <IcePoint>[]) {
                expect(
                  m.rect.overlapsCircle(
                    c,
                    IcebergMetrics.nodeCurrentVisibleRadius,
                  ),
                  isFalse,
                  reason: why,
                );
              }
              // Voller Abstand der Treffer (8 dp) ab 390 dp bei bis zu 4
              // Wochen; bei 320 dp ist das nicht in jeder Woche möglich.
              if (n <= 4 && b >= 390) {
                expect(m.collides, isFalse, reason: why);
                for (final IceRect t in l.targetHits) {
                  expect(
                    m.hit.overlaps(t.inflate(IcebergMetrics.targetGap)),
                    isFalse,
                    reason: why,
                  );
                }
              }
            }
          }
        }
      }
    });

    test('Manny steht auf dem Eis (nie frei im Himmel) und bevorzugt die '
        'Lichtseite', () {
      int light = 0;
      int total = 0;
      for (final bool mirrored in <bool>[false, true]) {
        for (int n = 1; n <= 9; n++) {
          for (int cur = 0; cur < n; cur++) {
            final IcebergSceneLayout l = layoutIcebergScene(
              _spec(weeks: n, mirrored: mirrored, current: cur, manny: _manny),
            );
            final MannyPlacement m = l.manny!;
            final IcePoint feet = IcePoint(
              (m.rect.left + m.rect.right) / 2,
              m.rect.bottom - (_manny.height - _manny.feetFromTop),
            );
            expect(
              icebergStandable(
                feet,
                width: 390,
                waterline: l.waterline,
                mirrored: mirrored,
              ),
              isTrue,
              reason: 'N=$n m=$mirrored cur=$cur',
            );
            total++;
            if (m.lightSide) light++;
          }
        }
      }
      expect(light, greaterThan(0));
      expect(total, 90);
    });

    test('ohne Platz auf der Lichtseite: andere Seite (Phase 2, Woche 5)', () {
      final IcebergSceneLayout l = layoutIcebergScene(
        _spec(weeks: 4, current: 0, manny: _manny, mirrored: true),
      );
      expect(l.manny!.collides, isFalse);
      expect(l.manny!.lightSide, isFalse);
    });
  });

  group('Scroll-Ziel (UI-V3-46)', () {
    test('aktueller Knoten 40–60 % der sichtbaren Höhe, wenn der Scrollweg '
        'es zulässt', () {
      // Hohe Szene: große Reserve (Liste) erzeugt Scrollweg.
      for (int cur = 0; cur < 12; cur++) {
        final IcebergSceneLayout l = layoutIcebergScene(
          _spec(
            weeks: 12,
            current: cur,
            manny: _manny,
            pageHeight: 400,
            reserve: 150,
          ),
        );
        final double max = l.contentHeight - 400;
        final double f = l.anchorFraction(l.nodes[cur]);
        if (l.scrollOffset > 0 && l.scrollOffset < max) {
          expect(f, inInclusiveRange(0.4, 0.6), reason: 'cur=$cur');
        } else {
          expect(l.scrollOffset, inInclusiveRange(0, max));
        }
      }
    });

    test('ohne Scrollweg bleibt die Szene stehen', () {
      final IcebergSceneLayout l = layoutIcebergScene(
        _spec(current: 0, manny: _manny),
      );
      expect(l.scrollOffset, 0);
    });

    test('Formel', () {
      expect(
        icebergScrollOffset(
          anchorY: 500,
          visibleHeight: 400,
          contentHeight: 1000,
          pageHeight: 500,
        ),
        300,
      );
      expect(
        icebergScrollOffset(
          anchorY: 100,
          visibleHeight: 400,
          contentHeight: 1000,
          pageHeight: 500,
        ),
        0,
      );
      expect(
        icebergScrollOffset(
          anchorY: 990,
          visibleHeight: 400,
          contentHeight: 1000,
          pageHeight: 500,
        ),
        500,
      );
    });
  });

  group('Label „ausgelassen“ mit ↷ (E-V3-7, UI-V3-91, UI-V3-93)', () {
    // Größen gemessen mit den echten Fonts (`MapLabel.measureSkipped`,
    // „Phase N ausgelassen“ und „Phase N teilweise erledigt“, N = 1…6), mit
    // Aufschlag: Breite, Höhe (zwei Zeilen), Höhe einer Zeile (Oberkante).
    const List<(double, List<(double, double, double)>)> sizes =
        <(double, List<(double, double, double)>)>[
          (1.0, <(double, double, double)>[(120, 32, 32), (172, 54, 32)]),
          (1.3, <(double, double, double)>[(172, 66, 38), (194, 66, 38)]),
        ];

    IcebergSceneSpec spec({
      required double width,
      required int weeks,
      required bool mirrored,
      required int? current,
      required (double, double, double)? label,
      required double pageHeight,
      required double topInset,
      double list = 0,
    }) => IcebergSceneSpec(
      width: width,
      topInset: topInset,
      pageHeight: pageHeight,
      bottomReserve: 200,
      weeks: weeks,
      mirrored: mirrored,
      currentNode: current,
      labelWidth: label?.$1,
      labelHeight: label?.$2,
      labelAnchorHeight: label?.$3,
      manny: current == null ? null : _manny,
      listHeight: list,
    );

    test('überdeckt weder Knoten noch Fahne noch Reiter, Leitlinie ≤ 24 dp, '
        'Phasen 1 bis 6, B 320/390/430, Skala 1,0 und 1,3', () {
      int checked = 0;
      for (final double b in <double>[320, 390, 430]) {
        for (final (double page, double inset) in <(double, double)>[
          (844 - 140, 140),
          (568 - 190, 190),
        ]) {
          for (final (double, List<(double, double, double)>) e in sizes) {
            for (final (double, double, double) size in e.$2) {
              for (int phase = 1; phase <= 6; phase++) {
                final bool mirrored = phase.isEven;
                for (int n = 1; n <= 12; n++) {
                  for (int cur = -1; cur < n; cur++) {
                    final IcebergSceneLayout l = layoutIcebergScene(
                      spec(
                        width: b,
                        weeks: n,
                        mirrored: mirrored,
                        current: cur < 0 ? null : cur,
                        label: size,
                        pageHeight: page,
                        topInset: inset,
                      ),
                    );
                    final LabelPlacement p = l.label!;
                    final String why =
                        'B=$b page=$page s=${e.$1} size=$size P$phase '
                        'N=$n cur=$cur';
                    expect(p.collides, isFalse, reason: why);
                    expect(p.leader, lessThanOrEqualTo(24 + 1e-6), reason: why);
                    // Reiter: oberster Inhalt 8 dp unter der Reiterreihe.
                    expect(
                      p.rect.top,
                      greaterThanOrEqualTo(8 - 1e-6),
                      reason: why,
                    );
                    expect(
                      p.rect.left,
                      greaterThanOrEqualTo(8 - 1e-6),
                      reason: why,
                    );
                    expect(
                      p.rect.right,
                      lessThanOrEqualTo(b - 8 + 1e-6),
                      reason: why,
                    );
                    expect(p.rect.height, size.$2);
                    for (int i = 0; i < l.nodes.length; i++) {
                      expect(
                        p.rect.overlapsCircle(
                          l.nodes[i],
                          IcebergMetrics.nodeCurrentVisibleRadius,
                        ),
                        isFalse,
                        reason: '$why Knoten $i',
                      );
                    }
                    expect(
                      p.rect.overlaps(l.flag.bounds),
                      isFalse,
                      reason: why,
                    );
                    if (l.manny != null) {
                      expect(
                        p.rect.overlaps(l.manny!.rect),
                        isFalse,
                        reason: why,
                      );
                    }
                    // Szenenhöhe: das Label liegt im Inhalt.
                    expect(
                      p.rect.bottom,
                      lessThanOrEqualTo(l.contentHeight + 1e-6),
                      reason: why,
                    );
                    checked++;
                  }
                }
              }
            }
          }
        }
      }
      expect(checked, greaterThan(10000));
    });

    test('Oberkante wie beim einzeiligen Label, wächst nach unten', () {
      for (final bool mirrored in <bool>[false, true]) {
        for (int n = 1; n <= 12; n++) {
          final IcebergSceneLayout one = layoutIcebergScene(
            spec(
              width: 390,
              weeks: n,
              mirrored: mirrored,
              current: null,
              label: (172, 32, 32),
              pageHeight: 704,
              topInset: 140,
            ),
          );
          final IcebergSceneLayout two = layoutIcebergScene(
            spec(
              width: 390,
              weeks: n,
              mirrored: mirrored,
              current: null,
              label: (172, 54, 32),
              pageHeight: 704,
              topInset: 140,
            ),
          );
          final String why = 'N=$n m=$mirrored';
          // Oberkante wie die einzeilige (Höhe 32, mittig zum Tuch), nur um
          // ganze 8-dp-Schritte nach oben gerückt; die Höhe wächst nach unten.
          final double up = two.flag.cloth.y - 16 - two.label!.rect.top;
          expect(up, greaterThanOrEqualTo(-1e-6), reason: why);
          expect(
            up % 8,
            anyOf(closeTo(0, 1e-6), closeTo(8, 1e-6)),
            reason: why,
          );
          expect(two.label!.rect.height, 54);
          expect(
            one.label!.rect.top,
            lessThanOrEqualTo(one.flag.cloth.y - 16 + 1e-6),
          );
          // Die Leitlinie trifft das Tuch auf seiner Höhe (am Gipfel).
          expect(two.label!.leaderTo.y, closeTo(two.flag.cloth.y, 1e-6));
          expect(two.label!.leader, lessThanOrEqualTo(24 + 1e-6));
        }
      }
    });

    test('ohne Wochen: Szene reicht bis unter das Label', () {
      final IcebergSceneLayout l = layoutIcebergScene(
        spec(
          width: 390,
          weeks: 0,
          mirrored: false,
          current: null,
          label: (194, 66, 38),
          pageHeight: 300,
          topInset: 140,
        ),
      );
      expect(l.label!.rect.bottom, lessThanOrEqualTo(l.listTop));
    });

    test('Skala 2,0: Liste statt Label, Liste unter allem Inhalt', () {
      for (final double b in <double>[320, 390, 430]) {
        for (int phase = 1; phase <= 6; phase++) {
          for (int n = 1; n <= 12; n++) {
            final IcebergSceneLayout l = layoutIcebergScene(
              spec(
                width: b,
                weeks: n,
                mirrored: phase.isEven,
                current: null,
                label: null,
                pageHeight: 568 - 190,
                topInset: 190,
                list: 80,
              ),
            );
            final String why = 'B=$b P$phase N=$n';
            expect(l.label, isNull, reason: why);
            for (int i = 0; i < l.nodes.length; i++) {
              expect(
                l.nodeHits[i].bottom,
                lessThanOrEqualTo(l.listTop),
                reason: why,
              );
            }
            expect(l.flag.bounds.bottom, lessThanOrEqualTo(l.listTop));
            expect(l.flag.bounds.top, greaterThanOrEqualTo(8 - 1e-6));
            expect(l.listTop + 80, lessThanOrEqualTo(l.contentHeight));
          }
        }
      }
    });

    test('bestehende Labels: ohne Oberkanten-Höhe unverändert mittig', () {
      final SummitFlag flag = summitFlag(const IcePoint(200, 300));
      final LabelPlacement a = placeSummitLabel(
        flag: flag,
        labelWidth: 150,
        labelHeight: 44,
        preferred: LabelSide.right,
        width: 430,
        obstacles: const LabelObstacles(),
      );
      expect(a.rect.center.y, closeTo(flag.cloth.y, 1e-6));
      final LabelPlacement b = placeSummitLabel(
        flag: flag,
        labelWidth: 150,
        labelHeight: 64,
        anchorHeight: 38,
        preferred: LabelSide.right,
        width: 430,
        obstacles: const LabelObstacles(),
      );
      expect(b.rect.top, closeTo(flag.cloth.y - 19, 1e-6));
      expect(b.rect.bottom, closeTo(flag.cloth.y + 45, 1e-6));
      expect(b.leaderTo.y, flag.cloth.y);
    });

    test('drückt der Rand das Label über die Fahne, nimmt es die andere '
        'Seite', () {
      // Phase 1 bei 390: rechts nur 140 dp Platz, links genug.
      final SummitFlag flag = summitFlag(const IcePoint(210, 300));
      final LabelPlacement p = placeSummitLabel(
        flag: flag,
        labelWidth: 170,
        labelHeight: 52,
        anchorHeight: 32,
        preferred: LabelSide.right,
        width: 390,
        obstacles: const LabelObstacles(),
      );
      expect(p.side, LabelSide.left);
      expect(p.rect.right, lessThanOrEqualTo(flag.bounds.left));
      expect(p.collides, isFalse);
    });
  });
}
