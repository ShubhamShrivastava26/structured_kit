import 'package:structured_kit_benchmark/failures.dart';
import 'package:test/test.dart';

const _schema = <String, Object?>{
  'type': 'object',
  'properties': {
    'a': {'type': 'string'},
    'n': {'type': 'integer'},
  },
  'required': ['a'],
};

void main() {
  const cases = <String, Set<String>>{
    '{"a": "x", "n": 1}': {},
    '```json\n{"a": "x"}\n```': {'code fence'},
    'Here it is:\n{"a": "x"}': {'text around the object'},
    '<think>hm</think>{"a": "x"}': {'thinking tags', 'text around the object'},
    '{"a": "x",}': {'trailing comma'},
    '{"a": "x", // hi\n "n": 1}': {'comment'},
    "{'a': 'x'}": {'single quotes'},
    '{“a”: “x”}': {'curly quotes'},
    '{a: "x"}': {'unquoted key'},
    '{"a": "x", "n": None}': {'Python literal', 'schema: wrong type'},
    '{"a": "x\ny"}': {'raw line break in a string'},
    '{"a": "x"\n "n": 1}': {'missing comma'},
    '{"a": "6" pan"}': {'unescaped quote in a string'},
    '{"a": hello}': {'unquoted text value'},
    '{"a": "x"': {'ends inside the object'},
    '{"a": "x]': {'ends inside the object'},
    '```json\n{"a": "x"\n```': {'code fence', 'ends inside the object'},
    '{"n": 1}': {'schema: missing'},
    '{"a": "x", "n": "1"}': {'schema: wrong type'},
    '{"a": "x", "b": 1}': {'schema: extra field'},
    '{"type": "object", "properties": {}}': {'copied the schema'},
    'Sorry, no.': {'no object'},
  };

  for (final MapEntry(key: text, value: causes) in cases.entries) {
    test(text, () {
      expect(failureCauses(text, _schema, cutOff: false), causes);
    });
  }
}
