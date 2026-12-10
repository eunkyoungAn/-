status: not_sent       # 슬랙 전송이 승인 대기로 멈춤. 소식은 2026-12-10 리포트에 합쳐 발송
type: daily
collected_via: page    # 채널 /videos 페이지 + WebSearch 교차확인
window: 최근 24시간 새 영상 6개 중 3건 + 12/7·12/8 미발송 2건 → 5건 수록
trigger: AI 유튜브 데일리 → 슬랙 (평일 09:17)
delivery: 텍스트 메시지 1건(포스터 링크·영상 링크·출처 포함)
slack_thread:
videos: 5dsbNngehvs, xs5EmF0Wg_g, Np09kWcQXzU, 9cAkSBXcPUk, dxWkSlGhonw, bcksryORmow
notes: 영상 내용(음성·자막) 미확인. 12/8 분은 slack_send_message 승인 대기로 미발송(열 번째 누락).
