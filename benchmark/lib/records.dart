/// Builds the input text and the right answer for each prompt from fixed lists.
///
/// Everything here is made up. The text includes quotes, line breaks and
/// accents because those are what real text contains and what models escape
/// wrongly.
library;

typedef Example = (String text, Map<String, Object?> expected);

T _at<T>(List<T> list, int i) => list[i % list.length];

/// [count] items of [list], starting at [i], without repeats.
List<T> _some<T>(List<T> list, int i, int count) => [
  for (var k = 0; k < count; k++) list[(i * 3 + k * 7) % list.length],
];

String _and(List<String> parts) => parts.length < 2
    ? parts.join()
    : '${parts.sublist(0, parts.length - 1).join(', ')} and ${parts.last}';

String _numbered(List<String> parts) =>
    [for (final (i, part) in parts.indexed) '${i + 1}. $part'].join('\n');

String _bullets(List<String> parts) => parts.map((p) => '- $p').join('\n');

// Recipes

Example recipe(int i) {
  final title = _dishes[i];
  final minutes = 10 + (i * 7) % 75;
  final level = _at(const ['easy', 'medium', 'hard'], i ~/ 2);
  final steps = _some(_steps, i, 3 + i % 3);
  final note = i.isEven ? _at(_notes, i ~/ 2) : null;
  final text = switch (i % 3) {
    0 =>
      '$title\n\nReady in $minutes minutes. Difficulty: $level.\n\n'
          '${_numbered(steps)}'
          '${note == null ? '' : '\n\nNote: $note'}',
    1 =>
      'Tonight I am making $title. It takes $minutes minutes and it is '
          '$level to make. Here is how: ${steps.join(' ')}'
          '${note == null ? '' : ' One note from me: $note'}',
    _ =>
      'Recipe: $title\nLevel: $level\nTime: $minutes min\nMethod:\n'
          '${_bullets(steps)}'
          '${note == null ? '' : '\nNote: $note'}',
  };
  return (
    text,
    {
      'title': title,
      'minutes': minutes,
      'level': level,
      'steps': steps,
      'note': ?note,
    },
  );
}

const _dishes = [
  'Moong Dal Tadka', 'Lemon Rice', "Grandma's Apple Pie", 'Paneer Bhurji',
  'Crème Brûlée', 'Masala Omelette', 'Tomato Soup', 'Aloo Paratha',
  'Pasta "alla Nonna"', 'Jeera Rice', 'Chana Masala', 'Banana Bread',
  'Vegetable Upma', 'Garlic Naan', "Shepherd's Pie", 'Mushroom Risotto',
  '10" Skillet Cornbread', 'Rajma', 'Jalapeño Poppers', 'Mango Lassi',
  'Poha', 'Pancakes', 'Palak Paneer', 'Greek Salad', 'Dal Makhani',
  'French Toast', 'Pav Bhaji', 'Chilli Paneer', 'Leek & Potato Soup',
  'Besan Chilla', 'Carrot Halwa', 'Phở Chay', 'Idli', 'Hummus',
  '"Lazy Sunday" Khichdi', 'Falafel', 'Roast Pumpkin Soup', 'Thai Green Curry',
  'Baked Beans on Toast', 'Kheer', //
];

const _steps = [
  'Rinse the lentils until the water runs clear.',
  'Chop the onions finely.',
  'Heat the oil in a deep pan.',
  'Add salt "to taste".',
  'Stir over a low flame for 5 minutes.',
  'Cover and simmer until soft.',
  'Roll the dough into 6" rounds.',
  "Don't let the garlic burn.",
  'Whisk everything together in a bowl.',
  'Bake at 180°C until golden.',
  'Let it rest for 10 minutes.',
  'Garnish with coriander, lemon and chilli.',
  'Season the pan: cumin first, then mustard seeds.',
  'Serve hot.',
  'Fold in the butter (cold, not melted).',
  'Mash half of it with the back of a spoon.',
];

const _notes = [
  'My mother calls this "the five o\'clock dish".',
  'Tastes better the next day.',
  'Use a 9" pan, not a smaller one.',
  'Freezes well, but only without the cream.',
  'If it says "low flame", it means low flame!',
  "It's not meant to be spicy.",
  'Leftovers make a good filling: just add cheese.',
];

// Events

Example event(int i) {
  final title = _at(_events, i);
  final date =
      '2027-${'${1 + (i * 5) % 12}'.padLeft(2, '0')}-'
      '${'${1 + (i * 11) % 28}'.padLeft(2, '0')}';
  final online = i % 3 == 1;
  final (venue, city) = _at(_venues, i * 3);
  final speakers = _some(_people, i, 1 + i % 4);
  final capacity = i % 4 == 3 ? null : 20 + (i * 35) % 480;
  final text = switch (i % 3) {
    0 =>
      '$title\nDate: $date\nVenue: $venue, $city\n'
          'Speakers: ${speakers.join(', ')}\nIn person only.'
          '${capacity == null ? '' : '\nSeats: $capacity'}',
    1 =>
      'Join us on $date for $title, streamed live online from $venue in '
          '$city. You will hear from ${_and(speakers)}.'
          '${capacity == null ? '' : ' There is room for $capacity people.'}',
    _ =>
      'Hi all,\n\n$title is happening on $date. We are meeting in person at '
          '$venue in $city; there is no online option. '
          'Speaking: ${_and(speakers)}.'
          '${capacity == null ? '' : ' Capacity is $capacity.'}\n\nSee you '
          'there!',
  };
  return (
    text,
    {
      'title': title,
      'date': date,
      'online': online,
      'venue': {'name': venue, 'city': city},
      'speakers': speakers,
      'capacity': ?capacity,
    },
  );
}

const _events = [
  'Flutter Pune Meetup',
  'Shipping "Boring" Software',
  'Design Systems Day',
  "Beginner's Guide to Dart",
  'Accessibility Workshop: Beyond Labels',
  'Release Engineering Night',
  'State Management, Compared',
  'Offline First',
  "What's New in Mobile",
  'Testing Without Tears',
  'Café & Code',
  'The "Small Models" Session',
  'Maps, Location and Privacy',
];

const _venues = [
  ('Town Hall', 'Pune'),
  ("St. Mary's Library", 'Bengaluru'),
  ('Room 4B, Tech Park', 'Hyderabad'),
  ('The "Old Mill"', 'Leeds'),
  ('Kulturhaus', 'Zürich'),
  ('Café Lumière', 'Montréal'),
  ('Innovation Centre', 'Nagpur'),
  ('Hall 2', 'São Paulo'),
  ('Riverside Studio', 'Dublin'),
  ('Lecture Theatre C', 'Mumbai'),
  ('Makers Space', 'Jaipur'),
];

const _people = [
  'Asha Rao', "Liam O'Connor", 'Meera Iyer', 'José García', 'Priya Nair',
  'Tom Becker', 'Zoë Martin', 'Vikram Shah', 'Ananya Das', 'Chen Wei',
  'Sara Lindqvist', 'Robert "Bob" Hill', 'Fatima Khan', 'Noah Kim',
  'Ishaan Gupta', 'Elena Petrova', 'Daniel Osei', //
];

// Orders

Example order(int i) {
  final orderId = 'ORD-${1040 + i * 17}';
  final customer = _at(_people, i * 5 + 2);
  final address = _at(_addresses, i);
  final items = [
    for (final (k, (name, price)) in _some(_goods, i, 1 + i % 4).indexed)
      {'name': name, 'quantity': 1 + (i + k * 2) % 5, 'unit_price': price},
  ];
  final delivery = _at(const ['standard', 'express', 'pickup'], i ~/ 3);
  final paid = i % 5 != 0;
  final lines = [
    for (final item in items)
      '${item['quantity']} x ${item['name']} at ${item['unit_price']} each',
  ];
  final text = switch (i % 2) {
    0 =>
      'Order $orderId\nCustomer: $customer\nAddress:\n$address\n\n'
          '${_bullets(lines)}\n\n'
          'Delivery: $delivery\nPayment: ${paid ? 'received' : 'not paid yet'}',
    _ =>
      '$customer placed order $orderId: ${_and(lines)}. Delivery method is '
          '$delivery and the order ${paid ? 'has been paid' : 'is unpaid'}. '
          'The address is:\n$address',
  };
  return (
    text,
    {
      'order_id': orderId,
      'customer': customer,
      'address': address,
      'items': items,
      'delivery': delivery,
      'paid': paid,
    },
  );
}

const _addresses = [
  '12 Lake Road\nFlat 4B\nPune 411001',
  '7 Hill Street, Leeds LS1 4AB',
  'Rose Cottage\nMill Lane\nYork YO1 9XX',
  '221 MG Road, Bengaluru 560001',
  'Bahnhofstrasse 10\n8001 Zürich',
  '45 Nehru Nagar\nNear "Sai" Temple\nNagpur 440010',
  "3 St. John's Terrace, Dublin D02 X285",
];

const _goods = [
  ('27" monitor', 189.99),
  ('USB-C cable', 7.5),
  ('Desk lamp', 24.0),
  ("Children's headphones", 18.25),
  ('Notebook (A5, ruled)', 3.2),
  ('Steel bottle', 12.99),
  ('"World\'s Best Dad" mug', 8.0),
  ('Laptop stand', 32.4),
  ('Keyboard, wireless', 45.0),
  ('Phone case', 11.15),
  ('3.5" drive bay', 14.6),
];

// Reviews

Example review(int i) {
  final product = _at(_products, i);
  final (sentiment, rating) = switch (i % 5) {
    0 => ('positive', 5),
    1 => ('mixed', 3),
    2 => ('negative', 1),
    3 => ('positive', 4),
    _ => ('negative', 2),
  };
  final pros = _some(_pros, i, sentiment == 'negative' ? 1 : 2 + i % 2);
  final cons = _some(_cons, i, sentiment == 'positive' ? i % 2 : 2);
  final comment = _at(_comments[sentiment]!, i ~/ 5);
  final recommended = sentiment == 'positive';
  final consText = cons.isEmpty ? 'none' : cons.join('; ');
  final text = switch (i % 2) {
    0 =>
      '$product\nRating: $rating/5\nOverall: $sentiment\n'
          'Pros: ${pros.join('; ')}\nCons: $consText\n\n$comment\n\n'
          'Would recommend: ${recommended ? 'yes' : 'no'}',
    _ =>
      'Review of $product, $rating out of 5 stars, $sentiment overall.\n'
          'What I liked: ${pros.join('; ')}.\n'
          'What I did not like: $consText.\nComment: $comment\n'
          'I would ${recommended ? '' : 'not '}recommend it.',
  };
  return (
    text,
    {
      'product': product,
      'rating': rating,
      'sentiment': sentiment,
      'pros': pros,
      'cons': cons,
      'comment': comment,
      'recommended': recommended,
    },
  );
}

const _products = [
  'Aero 24" Monitor', 'Brew Mate Kettle', 'TrailRunner 3 Shoes',
  "Baker's Stand Mixer", 'Lumo Desk Lamp', 'The "Quiet" Fan',
  'Nimbus Earbuds', 'Porta 6" Tripod', 'Clario Air Filter',
  'Café Grinder Pro', 'Stow Backpack 20L', //
];

const _pros = [
  'light',
  'easy to clean',
  'sharp 24" picture',
  'quiet',
  'good value',
  "doesn't wobble",
  'long battery life',
  'clear manual',
  'arrived early',
  'feels "premium"',
];

const _cons = [
  'short cable',
  'smells of plastic',
  'no spare parts',
  'the "auto" mode never works',
  'loud at night',
  'scratches easily',
  "can't be repaired",
  'heavy',
];

const _comments = {
  'positive': [
    'I told my sister "just buy it" and she did.',
    'Works exactly as described, no complaints.',
    'Two months in and it\'s still like new.\nVery happy.',
    'My son said, "Can we get another one?"',
  ],
  'mixed': [
    'Fine for the price, but "professional" is a stretch.',
    "It's good when it works.\nIt doesn't always work.",
    'Half of me loves it; the other half wants a refund.',
  ],
  'negative': [
    'The box said "ready to use". It was not.',
    'Broke on day two.\nSupport never replied.',
    "I've had better from a market stall.",
    'They call this "silent"? Really?',
  ],
};
