# 하트 마우스 안내 페이지

윈도우용 하트 마우스 효과를 다른 사람에게 나눠 줄 때 쓰는 한 장짜리 안내 페이지.

- `index.html`: 내려받기 단추, 실행 방법, 켜기·끄기, 알아 둘 점. 디자인은 `templates/커리어캐쳐-앱스타일/`(포인트 색만 분홍).
- `heart-mouse.zip`: `tools/heart-mouse/`의 `heart-mouse.ps1`, `heart-mouse-start.bat`을 묶은 것.
- 프로그램 원본은 `tools/heart-mouse/`. 원본을 고치면 zip을 다시 만든다.

```
cd tools && zip -r ../heart-mouse/heart-mouse.zip heart-mouse/heart-mouse.ps1 heart-mouse/heart-mouse-start.bat
```

- 주소(배포 후): `https://eunkyoungan.github.io/-/heart-mouse/` (실제 배포는 `gh-pages` 브랜치. 2026-12-12 기준 아직 올리지 않음)
