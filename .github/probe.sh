# Runs the keyboard experiment on a fresh iPad inside the Simulator app, with its keyboard connection on.
mkdir -p out
read -r runtime kind version <<< "$(python3 .github/pick.py)"; echo "using $runtime $kind $version"
SIM=$(xcrun simctl create probe "$kind" "$runtime"); way=connected; o=out/$way; mkdir -p $o
defaults write com.apple.iphonesimulator ConnectHardwareKeyboard -bool true
defaults write com.apple.iphonesimulator DevicePreferences -dict-add "$SIM" '{ConnectHardwareKeyboard=1;}'
xcrun simctl boot "$SIM" &
xcodebuild build-for-testing -project B737WB.xcodeproj -scheme B737WB -destination "id=$SIM" -derivedDataPath build > build.log 2>&1 || { grep -E "error:" build.log; tail -30 build.log; exit 1; }
xcrun simctl bootstatus "$SIM" -b > /dev/null
open -a Simulator --args -CurrentDeviceUDID "$SIM"; sleep 25
xcrun simctl install "$SIM" build/Build/Products/Debug-iphonesimulator/B737WB.app
xcrun simctl launch "$SIM" com.zbakh.b737wb -demo ok; sleep 12; xcrun simctl terminate "$SIM" com.zbakh.b737wb
screencapture -x $o/mac.png || true
xcrun simctl io "$SIM" recordVideo --codec=h264 --force $way.mov 2> $way.rec & rec=$!
for i in $(seq 1 150); do grep -q "Recording started" $way.rec && break; sleep 0.1; done
start=$(python3 -c 'import time; print(time.time())')
xcodebuild test-without-building -project B737WB.xcodeproj -scheme B737WB -only-testing:B737WBUITests/OnPadTests -destination "id=$SIM" -derivedDataPath build > $way.log 2>&1
kill -INT $rec; wait $rec
{ echo "start $start $version"; grep -E "MARK|error:|Test Case" $way.log; } | tee $o/marks.txt
cp "$(xcrun simctl get_app_container "$SIM" com.zbakh.b737wb data)/Documents/probe.txt" $o/
swift .github/frames.swift $way.mov $o/frames "$start" || cp $way.mov $o/
exit 0
