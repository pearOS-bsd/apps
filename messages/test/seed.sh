#!/bin/sh
# seed.sh DIR APP : makes DIR/chat.db (by starting APP once so it creates the tables) with two sample conversations (our own text), for screenshots.  macOS.
mkdir -p "$1"; DB="$1/chat.db"; rm -f "$DB"
N=$(( ($(date +%s) - 978307200) * 1000000000 ))
open -n --env MESSAGES_DIR="$1" "$2" >/dev/null 2>&1; sleep 5; pkill -x Messages
sqlite3 "$DB" "INSERT INTO handle(id,service) VALUES('ada@example.org','iMessage'),('+15550100','iMessage');
INSERT INTO chat(guid,style,state,chat_identifier,service_name) VALUES('iMessage;-;ada@example.org',45,3,'ada@example.org','iMessage'),('iMessage;-;+15550100',45,3,'+15550100','iMessage');
INSERT INTO message(guid,text,service,date,is_from_me,is_read,is_sent,error) VALUES('g1','Did you see the new engine notes?','iMessage',$N-3600000000000,0,0,0,0),('g2','Yes, they look great. I will send comments tonight.','iMessage',$N-3000000000000,1,1,1,0),('g3','Lunch tomorrow?','iMessage',$N-600000000000,0,0,0,0);
INSERT INTO chat_message_join VALUES(1,1,0),(1,2,0),(2,3,0);"
