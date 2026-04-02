#!/bin/bash
# NotifyPlace テスト通知送信スクリプト
# Usage: ./test_notification.sh [title] [message]

TITLE="${1:-NotifyPlace Test}"
MESSAGE="${2:-This is a test notification.}"

osascript -e "display notification \"$MESSAGE\" with title \"$TITLE\""
echo "Sent: \"$TITLE\" — \"$MESSAGE\""
