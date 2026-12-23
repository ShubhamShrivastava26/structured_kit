Rebuilt from the saved replies by `dart run bin/score.dart`.

Valid: the value matches the JSON Schema, checked by the same separate code for every tool. Wrong field: valid, but at least one field differs from the known right answer, with text compared exactly. Intervals are 95% Wilson intervals. The replies came from a Mac, so this measures the models and settings, not phone speed.

## qwen3.5:0.8b, prompt mode

120 replies, 59 of them retried.

| | Valid | 95% interval | Valid with a wrong field | All right |
| --- | --- | --- | --- | --- |
| Raw (jsonDecode) | 57 (47.5%) | 38.8 to 56.4% | 41 | 16 |
| Extracted | 61 (50.8%) | 42.0 to 59.6% | 44 | 17 |
| Repaired (StructuredKit, no retry) | 61 (50.8%) | 42.0 to 59.6% | 44 | 17 |
| Retried (StructuredKit, one retry) | 72 (60.0%) | 51.1 to 68.3% | 54 | 18 |
| partial_json 0.2.0 | 61 (50.8%) | 42.0 to 59.6% | 44 | 17 |
| partial_json 0.2.0, repairJson | 61 (50.8%) | 42.0 to 59.6% | 44 | 17 |
| llm_schema 0.1.0 | 61 (50.8%) | 42.0 to 59.6% | 44 | 17 |
| json_repair_flutter 2.0.2 | 61 (50.8%) | 42.0 to 59.6% | 44 | 17 |

## qwen3.5:0.8b, schema mode

120 replies, 0 of them retried.

| | Valid | 95% interval | Valid with a wrong field | All right |
| --- | --- | --- | --- | --- |
| Raw (jsonDecode) | 120 (100.0%) | 96.9 to 100.0% | 79 | 41 |
| Extracted | 120 (100.0%) | 96.9 to 100.0% | 79 | 41 |
| Repaired (StructuredKit, no retry) | 120 (100.0%) | 96.9 to 100.0% | 79 | 41 |
| Retried (StructuredKit, one retry) | 120 (100.0%) | 96.9 to 100.0% | 79 | 41 |
| partial_json 0.2.0 | 120 (100.0%) | 96.9 to 100.0% | 79 | 41 |
| partial_json 0.2.0, repairJson | 120 (100.0%) | 96.9 to 100.0% | 79 | 41 |
| llm_schema 0.1.0 | 120 (100.0%) | 96.9 to 100.0% | 79 | 41 |
| json_repair_flutter 2.0.2 | 120 (100.0%) | 96.9 to 100.0% | 79 | 41 |

## gemma3:1b, prompt mode

120 replies, 70 of them retried.

| | Valid | 95% interval | Valid with a wrong field | All right |
| --- | --- | --- | --- | --- |
| Raw (jsonDecode) | 0 (0.0%) | 0.0 to 3.1% | 0 | 0 |
| Extracted | 50 (41.7%) | 33.2 to 50.6% | 35 | 15 |
| Repaired (StructuredKit, no retry) | 50 (41.7%) | 33.2 to 50.6% | 35 | 15 |
| Retried (StructuredKit, one retry) | 51 (42.5%) | 34.0 to 51.4% | 35 | 16 |
| partial_json 0.2.0 | 50 (41.7%) | 33.2 to 50.6% | 35 | 15 |
| partial_json 0.2.0, repairJson | 50 (41.7%) | 33.2 to 50.6% | 35 | 15 |
| llm_schema 0.1.0 | 50 (41.7%) | 33.2 to 50.6% | 35 | 15 |
| json_repair_flutter 2.0.2 | 50 (41.7%) | 33.2 to 50.6% | 41 | 9 |

## gemma3:1b, schema mode

120 replies, 0 of them retried.

| | Valid | 95% interval | Valid with a wrong field | All right |
| --- | --- | --- | --- | --- |
| Raw (jsonDecode) | 120 (100.0%) | 96.9 to 100.0% | 102 | 18 |
| Extracted | 120 (100.0%) | 96.9 to 100.0% | 102 | 18 |
| Repaired (StructuredKit, no retry) | 120 (100.0%) | 96.9 to 100.0% | 102 | 18 |
| Retried (StructuredKit, one retry) | 120 (100.0%) | 96.9 to 100.0% | 102 | 18 |
| partial_json 0.2.0 | 120 (100.0%) | 96.9 to 100.0% | 102 | 18 |
| partial_json 0.2.0, repairJson | 120 (100.0%) | 96.9 to 100.0% | 102 | 18 |
| llm_schema 0.1.0 | 120 (100.0%) | 96.9 to 100.0% | 102 | 18 |
| json_repair_flutter 2.0.2 | 120 (100.0%) | 96.9 to 100.0% | 102 | 18 |

## granite4.1:3b, prompt mode

120 replies, 7 of them retried.

| | Valid | 95% interval | Valid with a wrong field | All right |
| --- | --- | --- | --- | --- |
| Raw (jsonDecode) | 113 (94.2%) | 88.4 to 97.1% | 30 | 83 |
| Extracted | 113 (94.2%) | 88.4 to 97.1% | 30 | 83 |
| Repaired (StructuredKit, no retry) | 113 (94.2%) | 88.4 to 97.1% | 30 | 83 |
| Retried (StructuredKit, one retry) | 116 (96.7%) | 91.7 to 98.7% | 30 | 86 |
| partial_json 0.2.0 | 113 (94.2%) | 88.4 to 97.1% | 30 | 83 |
| partial_json 0.2.0, repairJson | 113 (94.2%) | 88.4 to 97.1% | 30 | 83 |
| llm_schema 0.1.0 | 113 (94.2%) | 88.4 to 97.1% | 30 | 83 |
| json_repair_flutter 2.0.2 | 117 (97.5%) | 92.9 to 99.1% | 34 | 83 |

## granite4.1:3b, schema mode

120 replies, 0 of them retried.

| | Valid | 95% interval | Valid with a wrong field | All right |
| --- | --- | --- | --- | --- |
| Raw (jsonDecode) | 120 (100.0%) | 96.9 to 100.0% | 38 | 82 |
| Extracted | 120 (100.0%) | 96.9 to 100.0% | 38 | 82 |
| Repaired (StructuredKit, no retry) | 120 (100.0%) | 96.9 to 100.0% | 38 | 82 |
| Retried (StructuredKit, one retry) | 120 (100.0%) | 96.9 to 100.0% | 38 | 82 |
| partial_json 0.2.0 | 120 (100.0%) | 96.9 to 100.0% | 38 | 82 |
| partial_json 0.2.0, repairJson | 120 (100.0%) | 96.9 to 100.0% | 38 | 82 |
| llm_schema 0.1.0 | 120 (100.0%) | 96.9 to 100.0% | 38 | 82 |
| json_repair_flutter 2.0.2 | 120 (100.0%) | 96.9 to 100.0% | 38 | 82 |

## All models, prompt mode

360 replies, 136 of them retried.

| | Valid | 95% interval | Valid with a wrong field | All right |
| --- | --- | --- | --- | --- |
| Raw (jsonDecode) | 170 (47.2%) | 42.1 to 52.4% | 71 | 99 |
| Extracted | 224 (62.2%) | 57.1 to 67.1% | 109 | 115 |
| Repaired (StructuredKit, no retry) | 224 (62.2%) | 57.1 to 67.1% | 109 | 115 |
| Retried (StructuredKit, one retry) | 239 (66.4%) | 61.4 to 71.1% | 119 | 120 |
| partial_json 0.2.0 | 224 (62.2%) | 57.1 to 67.1% | 109 | 115 |
| partial_json 0.2.0, repairJson | 224 (62.2%) | 57.1 to 67.1% | 109 | 115 |
| llm_schema 0.1.0 | 224 (62.2%) | 57.1 to 67.1% | 109 | 115 |
| json_repair_flutter 2.0.2 | 228 (63.3%) | 58.2 to 68.1% | 119 | 109 |

## All models, schema mode

360 replies, 0 of them retried.

| | Valid | 95% interval | Valid with a wrong field | All right |
| --- | --- | --- | --- | --- |
| Raw (jsonDecode) | 360 (100.0%) | 98.9 to 100.0% | 219 | 141 |
| Extracted | 360 (100.0%) | 98.9 to 100.0% | 219 | 141 |
| Repaired (StructuredKit, no retry) | 360 (100.0%) | 98.9 to 100.0% | 219 | 141 |
| Retried (StructuredKit, one retry) | 360 (100.0%) | 98.9 to 100.0% | 219 | 141 |
| partial_json 0.2.0 | 360 (100.0%) | 98.9 to 100.0% | 219 | 141 |
| partial_json 0.2.0, repairJson | 360 (100.0%) | 98.9 to 100.0% | 219 | 141 |
| llm_schema 0.1.0 | 360 (100.0%) | 98.9 to 100.0% | 219 | 141 |
| json_repair_flutter 2.0.2 | 360 (100.0%) | 98.9 to 100.0% | 219 | 141 |
