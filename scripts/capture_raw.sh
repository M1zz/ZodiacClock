#!/bin/zsh
# 스크린샷 원본을 찍는다. 디버그 빌드의 -demoMinutes · -demoScreen 인자로 시각과 화면을 고정한다.
# 사용법: scripts/capture_raw.sh <iphone|ipad|watch> <시뮬레이터 UDID> <.app 경로>
# 한 언어만: ONLY_LANG=en scripts/capture_raw.sh ...
# 결과: docs/screenshots/raw/<기기>/<언어>/NN-*.png. 하나라도 못 찍으면 끝 코드 1.
set -u
KIND=$1 UDID=$2 APP=$3
ROOT=${0:A:h:h}
ID=com.leeo.ZodiacClock
[[ $KIND == watch ]] && ID=com.leeo.ZodiacClock.watchkitapp
FAILED=0

xcrun simctl install $UDID "$APP" || exit 1

shot() { # 이름 분 [추가 인자...]
  local name=$1 minutes=$2; shift 2
  local out=$ROOT/docs/screenshots/raw/$KIND/$LANG_CODE/$name.png
  mkdir -p ${out:h}; rm -f $out
  [[ $KIND != watch ]] && xcrun simctl status_bar $UDID override --time $(printf '%d:%02d' $((minutes / 60)) $((minutes % 60))) \
    --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4
  # 워치 시뮬레이터는 실행 명령이 가끔 멈춘다. 12초 안에 안 끝나면 끊고 세 번까지 다시 한다.
  local launched=0
  for attempt in 1 2 3; do
    if perl -e 'alarm 12; exec @ARGV' xcrun simctl launch --terminate-running-process $UDID $ID -demoMinutes $minutes \
      -AppleLanguages "($LANG_CODE)" -AppleLocale $REGION "$@" >/dev/null 2>&1; then launched=1; break; fi
  done
  if (( launched )); then
    sleep 3
    xcrun simctl io $UDID screenshot $out >/dev/null 2>&1
  fi
  [[ -s $out ]] || { echo "못 찍음: $out"; FAILED=1; }
}

for LANG_CODE REGION in ko ko_KR en en_US; do
  [[ -n ${ONLY_LANG:-} && $ONLY_LANG != $LANG_CODE ]] && continue
  shot 01-now 515
  shot 02-last-hour 695
  if [[ $KIND != watch ]]; then
    shot 03-timer 620 -demoScreen timer -timer.end $(( $(date +%s) + 1500 ))
    shot 04-routines 620 -demoScreen routines
  fi
  if [[ $KIND == watch ]]; then
    shot 03-next 515 -demoScreen next
  else
    shot 05-night 1400
  fi
done
exit $FAILED
