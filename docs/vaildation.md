# Steam API 원천 데이터 적재 검증

2026-12-29에 PostgreSQL `raw.steam_api_response`를 조회한 결과, 누적 **91,005행**을 확인했다. 일별 건수를 비교해 9월 29일의 초과 적재 5행과 10월 24일·25일의 수집 공백을 발견.

| 검증 항목 | 기준 | 확인 결과 |
|---|---|---|
| 일별 적재량 | 게임 200개 × 응답 5종 = 1,000행 | 9월 29일 1,005행 |
| 게임별 반복 관측 | 하루에 게임·응답 종류별 1행 예상 | 게임 `2358720`의 응답 5종을 각각 2회 저장 |
| 수집 날짜 연속성 | 매일 수집 | 10월 23일 다음 조회 날짜가 10월 26일 |
| 응답 종류별 적재량 | 날짜·응답 종류별 서로 다른 게임 200개, 총 200행 | 9월 30일~10월 6일의 35개 조합 모두 충족 |

> 아래 표는 당시의 수동 조회 결과다. `snapshot_date`는 한국 기준 날짜이고 `collected_at`은 UTC 수집 시각이다. 원천 테이블은 수집 이력을 계속 보존하므로 조회 시점에 따라 누적 건수가 달라짐.

## 1. 누적 적재량과 마지막 수집 날짜

```sql
SELECT MAX(snapshot_date) AS latest_date,
       COUNT(*) AS total_rows
FROM raw.steam_api_response;
```

| latest_date | total_rows |
|---|---:|
| 2026-12-29 | 91,005 |

한 행은 한 게임에 대해 저장한 API 응답 한 건이다. 예를 들어 한 게임의 리뷰 응답에 여러 리뷰가 포함되어도 원천 테이블에는 한 행으로 저장.

## 2. 일별 초과 적재와 누락 날짜

```sql
SELECT snapshot_date, COUNT(*) AS row_count
FROM raw.steam_api_response
GROUP BY snapshot_date
ORDER BY snapshot_date;
```

일별 조회 결과 중 두 구간을 발췌했다.

| snapshot_date | row_count |
|---|---:|
| 2026-09-28 | 1,000 |
| 2026-09-29 | **1,005** |
| 2026-09-30 | 1,000 |
| 2026-10-01 | 1,000 |

| snapshot_date | row_count |
|---|---:|
| 2026-10-22 | 1,000 |
| 2026-10-23 | 1,000 |
| 2026-10-26 | 1,000 |
| 2026-10-27 | 1,000 |

`GROUP BY`는 저장된 행이 있는 날짜만 반환한다. 따라서 10월 24일과 25일은 건수가 0으로 표시되지 않고 결과에서 빠졌다. 날짜의 공백을 확인한 뒤 수집 로그와 시스템 기록을 대조함.

- **10월 24일** — Steam 리뷰 요청 실패로 00:00:15 KST에 배치가 종료됐다(`exit=1`). 로그에 HTTP 상태 코드는 남아 있지 않았다.
- **10월 25일** — 시스템 종료 기록(10월 24일 01:23 KST)과 다음 부팅 기록(10월 26일 18:25 KST) 사이에 예약 시각이 포함된다. 당시 서버가 꺼져 있어 수집 작업이 실행되지 않은 것으로 판단했다.

[수집 장애별 확인 과정과 개선 계획](./troubleshooting.md)

## 3. 9월 29일에 5행이 더 쌓인 이유

### 같은 게임과 응답 종류가 두 번 이상 저장됐는지 확인

```sql
SELECT game_id, source, COUNT(*) AS row_count
FROM raw.steam_api_response
WHERE snapshot_date = '2026-09-29'
GROUP BY game_id, source
HAVING COUNT(*) > 1;
```

| game_id | source | row_count |
|---:|---|---:|
| 2358720 | itad_acitve_shops | 2 |
| 2358720 | itad_lookup | 2 |
| 2358720 | itad_prices | 2 |
| 2358720 | steam_app | 2 |
| 2358720 | steam_reviews | 2 |

`itad_acitve_shops`는 운영 테이블에 저장된 표기 그대로다. 각 응답 종류에서 예상보다 1행씩 더 확인되어 일별 초과분 5행과 일치했다.

### 두 관측의 수집 시각 비교

```sql
SELECT game_id, source, snapshot_date, collected_at
FROM raw.steam_api_response
WHERE snapshot_date = '2026-09-29'
  AND game_id = 2358720
ORDER BY collected_at;
```

조회된 10행을 수집 시각별로 요약했다.

| collected_at (UTC) | 한국 시각 (KST, 초 단위) | 응답 종류 수 | 저장 행 수 |
|---|---|---:|---:|
| 2026-09-29 13:39:25.02779+00 | 2026-09-29 22:39:25 | 5 | 5 |
| 2026-09-29 14:37:45.091546+00 | 2026-09-29 23:37:45 | 5 | 5 |

원천 테이블의 고유 기준은 `(game_id, source, collected_at)`이다. 수집 시각이 달라 두 관측 모두 저장됐다. 이 조회로 확인한 것은 같은 날 두 번 관측했다는 사실이며, 두 응답의 내용이 동일한지는 별도로 비교해야 한다.

**정제 계획** — 원천 이력은 유지하고, 일별 정제 단계에서 날짜·게임별로 가격과 리뷰가 함께 유효한 최신 수집 회차를 선택할 예정.

## 4. 응답 종류별 게임 수와 적재 건수 대조

일별 합계가 1,000행이어도 한 게임이 빠지고 다른 게임이 두 번 저장되면 합계는 그대로다. 2026-10-06에 실시한 7일간의 적재 검증에서는 날짜와 응답 종류별로 서로 다른 게임 수와 전체 행 수를 비교했다.

```sql
SELECT snapshot_date, source,
       COUNT(DISTINCT game_id) AS games,
       COUNT(*) AS rows
FROM raw.steam_api_response
WHERE snapshot_date BETWEEN DATE '2026-09-30' AND DATE '2026-10-06'
GROUP BY snapshot_date, source
ORDER BY snapshot_date, source;
```

| 조회 결과 요약 | 확인값 |
|---|---:|
| 날짜와 응답 종류의 조합 | 7일 × 5종 = 35개 |
| 조합별 서로 다른 게임 수 | 모두 200개 |
| 조합별 저장 행 수 | 모두 200행 |
| 해당 기간의 총 적재량 | 7,000행 |

이 기간의 각 조합에서 게임 ID 중복은 발견되지 않았다. 수집 대상 CSV와 실제 게임 ID 목록의 일치 여부, 응답 본문의 가격·통화·리뷰 값은 이 집계만으로 확인할 수 없다.

[프로젝트 개요로 돌아가기](../README.md)
