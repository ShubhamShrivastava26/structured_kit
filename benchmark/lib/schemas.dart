/// The four schemas used by the benchmark, by name.
const schemas = <String, Map<String, Object?>>{
  'recipe': _recipe,
  'event': _event,
  'order': _order,
  'review': _review,
};

const _string = {'type': 'string'};
const _strings = {'type': 'array', 'items': _string};

const _recipe = <String, Object?>{
  'type': 'object',
  'properties': {
    'title': _string,
    'minutes': {'type': 'integer', 'minimum': 1},
    'level': {
      'type': 'string',
      'enum': ['easy', 'medium', 'hard'],
    },
    'steps': _strings,
    'note': {
      'type': ['string', 'null'],
    },
  },
  'required': ['title', 'minutes', 'level', 'steps'],
  'additionalProperties': false,
};

const _event = <String, Object?>{
  'type': 'object',
  'properties': {
    'title': _string,
    'date': {'type': 'string', 'description': 'As YYYY-MM-DD'},
    'online': {'type': 'boolean'},
    'venue': {
      'type': 'object',
      'properties': {'name': _string, 'city': _string},
      'required': ['name', 'city'],
      'additionalProperties': false,
    },
    'speakers': _strings,
    'capacity': {
      'type': ['integer', 'null'],
      'minimum': 1,
    },
  },
  'required': ['title', 'date', 'online', 'venue', 'speakers'],
  'additionalProperties': false,
};

const _order = <String, Object?>{
  'type': 'object',
  'properties': {
    'order_id': _string,
    'customer': _string,
    'address': _string,
    'items': {
      'type': 'array',
      'items': {
        'type': 'object',
        'properties': {
          'name': _string,
          'quantity': {'type': 'integer', 'minimum': 1},
          'unit_price': {'type': 'number', 'minimum': 0},
        },
        'required': ['name', 'quantity', 'unit_price'],
        'additionalProperties': false,
      },
      'minItems': 1,
    },
    'delivery': {
      'type': 'string',
      'enum': ['standard', 'express', 'pickup'],
    },
    'paid': {'type': 'boolean'},
  },
  'required': ['order_id', 'customer', 'address', 'items', 'delivery', 'paid'],
  'additionalProperties': false,
};

const _review = <String, Object?>{
  'type': 'object',
  'properties': {
    'product': _string,
    'rating': {'type': 'integer', 'minimum': 1, 'maximum': 5},
    'sentiment': {
      'type': 'string',
      'enum': ['positive', 'mixed', 'negative'],
    },
    'pros': _strings,
    'cons': _strings,
    'comment': {'type': 'string', 'description': "The reviewer's own words"},
    'recommended': {'type': 'boolean'},
  },
  'required': [
    'product',
    'rating',
    'sentiment',
    'pros',
    'cons',
    'comment',
    'recommended',
  ],
  'additionalProperties': false,
};
