# Steam Store Data Pipeline - 장범진
Steam 상점 데이터 기반 ELT 파이프라인 및 게임 상품 데이터마트 구축


## 1. 프로젝트 목적

Steam 게임의 가격과 리뷰 데이터를 매일 수집하고, 정제 및 집계 과정을 거쳐 분석에 활용할 수 있는 데이터 파이프라인을 구축하는 개인 프로젝트입니다.

- APi 데이터 수집 및 원본 보존
- 데이터 수집 자동화
- 데이터 품질 및 정합성 관리
- 재처리 가능한 데이터 파이프라인 구축
- 가격, 할인 변화와 리뷰 변화 조회를 위한 데이터 마트 구축

## 2. 기술 스택
| 구분 | 기술 |
|---|---|
| Language | Python, SQL |
| Database | PostgreSQL 15 |
| Infrastructure | AWS EC2, Ubuntu |
| Container | Docker, Docker Compose |
| Scheduling | Linux cron, Shell Script |
| Data Source | Steam API, ITAP API |
| Version Control | Git, GitHub |

## 3. 데이터 파이프라인 구조

```mermaid
flowchart TD
	A[Steam / ITAD API] --> B[Python 데이터<br/>수집]
	B --> C[PostgreSQL Raw]
	C -.-> D[Staging]
	D -.-> E[Data Mart]
	F[Cron / Shell Script] --> B
	B --> G[실행 로그]
```

실선 : 구현 완료
점선 : 구현 예정

ELT 방식을 채택해 API 원본 응답을 먼저 PostgreSQL에 저장하고, SQL을 사용해 정제, 집계하는 구조로 설계.

## 4. 수집 및 운영 현황

2026-12-29 조회 결과 기준

| 항목 | 내용 |
|---|---|
| 수집 대상 | Steam 게임 200개 |
| 수집 시작일 | 2026-09-28 |
| 수집 주기 | 매일 00:00 KST |
| 게임별 API 응답 | 5종 |
| 일별 예상 적재량 | 1,000행 |
| 누적 Raw 데이터 | 91,005행 |
| 실행 환경 | AWS EC2|

# 5. 주요 구현 내용

### 데이터 수집 및 적재

- CSV 기반 수집 대상 게임 관리
- Steam 게임 정보, 리뷰 조회
- ITAD 게임 정보, 가격 조회
- API 원본 응답을 JSONB 형식으로 저장
- 게임별 트랜잭션 commit 및 DB 오류 rollback 처리
- 수집 시각(UTC)과 기준 날짜(KST) 관리

### 자동화 및 운영

- cron 기반 일별 자동 수집
- Shell Script 기반 실행 환경 구성
- flock을 이용해 동시 실행 방지
- 실행 시작, 종료 시각과 종료 코드 log 기록
- 환경 변수(env)를 활용한 API 키와 DB 접속 정보 관리

### 6. Raw 데이터 저장 구조

테이블 : raw.steam_api_response

| 컬럼 | 설명 | 
|---|---|
| raw_id | 원천 데이터 행 식별자 | 
| game_id | Steam 게임 식별자 |
| source | API 응답 출처 |
| request_params | API 요청 조건 |
| payload | API 요청 응답(JSONB) |
| collected_at | 실제 수집 시각 |
| snapshot_date | 한국 기준 수집 날짜 | 

동일 게임 및 API의 수집 이력을 보존하며, 일별 중복 관측을 stg 정제 단게에서 처리할 예정입니다.

## 7. 저장소 구조

```text

.
├── docs/
	├─── workplan.md
	└───troubleshooting.md
├── notebooks/
	├─── steam_extract_prototype.ipynb
├─── Steam_Store_Pipeline_Extract.py
├─── Steam_Store_Pipeline_Extract.ipynb
├─── Steam_Store_list_200_utf8.csv
├─── docker-compose.yml
├─── run_collect.sh
├─── requirenments.txt
├─── .env.example
├─── .gitignore
├─── README.md
```
- docs/ : 작업 계획, 트러블슈팅 기록
- notebooks/ : 초기 API 연동 및 수집 기능 실험 기록
- Steam_Store_Pipeline_Extract.py : 실제 운영 및 유지보수 대상 코드
- run_collect.sh : 일별 수집 자동화 및 로그 관리

## 8. 실행 방법

Linux 환경에서 Python, Docker 및 Docker Compose가 설치되어 있어야 합니다.

### Python 환경 구성

```bash
python3 -m venv .venv
source .ven/bin/activate
pip install -r requirements.txt
```

### PostgreSQL 실행

```bash
docker compose up -d
```

### 데이터 수집 실행

``` bash 
bash run_collect.sh
```

실행 결과는 lgos 디렉터리에 저장됩니다.

### 자동 실행

운영 서버의 시간대를 Asia/Seoul로 설정. crontab을 이용해 매일 00시에 실행.

## 9. 데이터 품질 및 장애 분석

PostgreSQL에 적재된 원천 데이터를 SQL로 검증. 수집 log와 시스템 기록을 통해 이슈 발생 원인 분석.

### 데이터 적재 검증

- 누적 데이터 적재 건수 확인
- 날짜 별 예상 적재량과 실제 적재량 비교
- 동일 게임 및 API의 중복 관측 확인
- 날짜별 수집 누락 확인
- API별 적재 건수 및 게임 수 비교

[데이터 검증 SQL 및 실제 조회 결과](docs/validation.md)

### 운영 장애 분석

- 동일 일자 중복 관측 데이터 발생
- API 요청 실패에 따른 배치 중단
- EC2 종료에 따른 예약 수집 누락

[트러블슈팅 기록 및 개선 방향](docs/troubleshooting.md)

## 10. 프로젝트 진행 현황

- [o] AWS EC2 실행 환경 구축
- [o] Docker 및 PostgreSQL 환경 구축
- [o] API 데이터 수집
- [o] Raw 데이터 적재
- [o] 일별 수집 자동화
- [o] 실행 로그 관리
- [o] 적재 건수 및 중복, 누락 현황 수동 확인
- [ ] Staging 데이터 정제
- [ ] Data Mart 구축
- [ ] 데이터 품질 검증 자동화
- [ ] 멱등성 및 재처리 검증
- [ ] API 장애 대응 개선


[상세 작업계획서](docs/workplan.md)

- API 참고 문서 : 
	- Steam API 공식 문서 주소: https://partner.steamgames.com/doc/webapi/ISteamUser?l=koreana
	- 게임 가격 관련 API 문서 주소 (IsThereAnyDeal-게임 판매처 간 가격 비교 사이트):  
		https://isthereanydeal.com/apps/
