status: not_sent       # 슬랙 전송이 승인 대기로 멈춤. 소식은 2026-12-03 리포트에 합쳐 발송
type: daily
collected_via: page    # 채널 /videos 페이지 + WebSearch 교차확인
window: 최근 24시간 새 영상 6개 중 1건 + 12/1 미발송 3건 → 4건 수록
trigger: AI 유튜브 데일리 → 슬랙 (평일 09:17)
delivery: 텍스트 메시지 1건(포스터 링크·영상 링크·출처 포함)
slack_thread:
videos: OMJP67YRNXc, ez4UG_tOltM, LmvFi7__9fc, rpBDJkxxut8, JlOGuapN_5k, DZZAm9-GiVA
notes: 영상 내용(음성·자막) 미확인. 12/1 분은 slack_send_message 승인 대기로 미발송(여섯 번째 누락).
