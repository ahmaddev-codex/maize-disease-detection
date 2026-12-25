/// The plain words the farmer reads for each class, in the order of kDiseases.
/// Every step restates one line of `treatments` or `prevention` in diseases.dart:
/// change the science there first, then the wording here.
class FarmerCopy {
  const FarmerCopy({
    required this.summary,
    required this.sign,
    this.steps = const [],
    this.nextSeason = const [],
  });

  final String summary;

  /// What to look for on the leaf.
  final String sign;

  /// What to do now, most important first. The first one is always the spray.
  final List<String> steps;
  final List<String> nextSeason;
}

const kReadLabelFirst =
    'Read the label first: how much to use, what to wear, when you can harvest.';

const List<FarmerCopy> kFarmerCopy = [
  FarmerCopy(
    summary: 'A fungus that dries out the leaves.',
    sign: 'Long grey-green marks',
    steps: [
      'Spray mancozeb or azoxystrobin',
      'Remove and destroy badly damaged leaves',
      'Leave space between plants for air',
      'Do not water from above',
    ],
    nextSeason: [
      'Plant a resistant seed: SAMMAZ 15 or 17',
      'Grow a different crop on this land first',
      'Clear away old maize stalks',
      'Ask about a preventive spray when the tassels appear',
    ],
  ),
  FarmerCopy(
    summary: 'A fungus that spreads fast in cool, damp weather.',
    sign: 'Small brick-red spots, both sides',
    steps: [
      'Spray propiconazole or tebuconazole',
      'Start as soon as you see red spots',
      'Azoxystrobin also works',
      'Still there after 14 days? Spray again if the label allows it',
    ],
    nextSeason: [
      'Plant early',
      'Choose a seed that resists rust',
      'Check the field every week in wet weather',
      'Ask about a preventive spray if nearby farms have rust',
    ],
  ),
  FarmerCopy(
    summary: 'A fungus that likes warm, wet leaves.',
    sign: 'Narrow tan marks between veins',
    steps: [
      'Spray azoxystrobin or pyraclostrobin',
      'Mix with a triazole if both labels allow it',
      'Start when marks show on the lower leaves',
      'Cover the whole leaf with spray',
    ],
    nextSeason: [
      'Leave more space between plants',
      'Do not water in the evening',
      'Clear away old maize stalks',
      'Buy certified, disease-free seed',
    ],
  ),
  FarmerCopy(summary: 'Nothing to do today.', sign: 'No marks'),
];
