#!/bin/bash

#스팀 코드 파일위치로 이동. 실패시 종료
cd /home/ubuntu/steam_portfolio || exit 1 

#로그 파일 폴더 생성 (없을 경우)
mkdir -p logs || exit 1 

# lock 파일 열기
exec 9>collect.lock
# 파일 읽기 9번에 연결
/usr/bin/flock -n 9 || exit 0

#log파일에 2,1번 모두 저장 (일반출력, 오류 출력)
exec >> "logs/collect_$(date +%F).log" 2>&1
# 시작 지점 출력
echo "START $(date -Is)"

#CSV 첫번째 행부터 수집, 바로 출력하기
START_INDEX=0 /home/ubuntu/steam_portfolio/.venv/bin/python -u Steam_Store_Pipeline_Extract.py
# py프로그램의 종료 코드 저장
run_exit_code=$?

#종료 시 종료 데이터, 코드 출력
echo "END $(date -Is) exit=$run_exit_code"
#Python 종료를 Shell로 전달.
exit "$run_exit_code"
