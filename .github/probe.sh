# Runs the keyboard experiment with real clicks on fresh iPads in the Simulator app: keyboard connected, then not connected.
mkdir -p out; brew install --quiet cameroncooke/axe/axe > axe.log 2>&1 || tail -5 axe.log; axe --version
read -r runtime kind version <<< "$(python3 .github/pick.py)"; echo "using $runtime $kind $version"
A=$(xcrun simctl create connected "$kind" "$runtime"); B=$(xcrun simctl create apart "$kind" "$runtime")
xcrun simctl boot "$A" &
xcodebuild build -project B737WB.xcodeproj -scheme B737WB -destination "id=$A" -derivedDataPath build > build.log 2>&1 || { grep -E "error:" build.log; tail -30 build.log; exit 1; }
for way in connected apart; do
  if [ $way = connected ]; then SIM=$A; on=1; yes=true; else SIM=$B; on=0; yes=false; fi
  o=out/$way; mkdir -p $o; echo "start 0 $version" > $o/marks.txt
  defaults write com.apple.iphonesimulator ConnectHardwareKeyboard -bool $yes
  defaults write com.apple.iphonesimulator DevicePreferences -dict-add "$SIM" "{ConnectHardwareKeyboard=$on;}"
  xcrun simctl bootstatus "$SIM" -b > /dev/null
  open -a Simulator --args -CurrentDeviceUDID "$SIM"; sleep 25
  xcrun simctl install "$SIM" build/Build/Products/Debug-iphonesimulator/B737WB.app
  xcrun simctl launch "$SIM" com.zbakh.b737wb -demo ok; sleep 12
  screencapture -x $o/mac.png
  xcrun simctl io "$SIM" recordVideo --codec=h264 --force $way.mov 2> $way.rec & rec=$!
  for i in $(seq 1 150); do grep -q "Recording started" $way.rec && break; sleep 0.1; done
  start=$(python3 -c 'import time; print(time.time())')
  python3 .github/drive.py "$SIM" $o
  kill -INT $rec; wait $rec
  cp "$(xcrun simctl get_app_container "$SIM" com.zbakh.b737wb data)/Documents/probe.txt" $o/
  swift .github/frames.swift $way.mov $o/frames "$start" || cp $way.mov $o/
  osascript -e 'quit app "Simulator"'; sleep 5; xcrun simctl shutdown all; sleep 3
done
exit 0
