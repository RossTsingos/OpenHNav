#!/usr/bin/env node
"use strict";
// Offline, read-only GCF trace metrics. Never emits raw trace lines or device identifiers.
function analyze(text) {
  const counts = {lines:0,gcf_records:0,a2dp_connect_ok:0,a2dp_configure_ok:0,a2dp_start_ok:0,media_connected:0,media_disconnected:0,avrcp_no_resources:0,avrcp_role_parse_errors:0,history_remove_calls:0,history_empty_address_calls:0,history_remove_error_responses:0,history_delete_errors:0};
  const events=[];
  for (const line of text.split(/\r?\n/)) {
    if (!line.trim()) continue;
    counts.lines++;
    const m = /^<GCF\s+\d+\s+TS_(\d+)_(\d+)>(.*)$/.exec(line);
    if (!m) continue;
    counts.gcf_records++;
    const body=m[3];
    const tags=[];
    for (const [verb,key] of [["Connect","a2dp_connect_ok"],["Configure","a2dp_configure_ok"],["Start","a2dp_start_ok"]]) {
      if (body.startsWith("RESP ") && body.includes(" BSS_A2DP_"+verb+" ") && body.includes("result=BSS_A2DP_OK")) tags.push(key);
    }
    if (body.startsWith("EVNT ") && body.includes("NAME=MEDIAPLAYER_EV_CONNECTIONSTATE ")) {
      if (body.includes("connection_state=CONNECTION_STATE_CONNECTED ")) tags.push("media_connected");
      if (body.includes("connection_state=CONNECTION_STATE_DISCONNECTED ")) tags.push("media_disconnected");
    }
    if (body.startsWith("RESP ") && body.includes(" BSS_AVRCP_Connect ") && body.includes("BSS_AVRCP_REASON_NO_RESOURCES")) tags.push("avrcp_no_resources");
    if (body.includes("error when parsing localChannelRole")) tags.push("avrcp_role_parse_errors");
    if (body.includes(" BSS_GAP_ConnectionHistoryEntryRemove ")) {
      if (body.startsWith("CALL ")) {
        tags.push("history_remove_calls");
        if (body.includes("address=''")) tags.push("history_empty_address_calls");
      }
      if (body.startsWith("RESP ") && body.includes("error=BSS_GAP_ERROR")) tags.push("history_remove_error_responses");
    }
    if (body.includes("CH_deleteDevice() for service list failed")) tags.push("history_delete_errors");
    for (const kind of tags) {
      counts[kind]++;
      if (!kind.startsWith("history_") || counts[kind]===1) events.push({clock_domain:m[1],tick:Number(m[2]),kind});
    }
  }
  return {counts,events,assessment:{
    a2dp_start_observed:counts.a2dp_start_ok>0,
    media_connection_observed:counts.media_connected>0,
    avrcp_failure_observed:counts.avrcp_no_resources>0||counts.avrcp_role_parse_errors>0,
    history_retry_pattern_observed:counts.history_empty_address_calls>=2&&counts.history_remove_error_responses>=2,
    audible_playback:"not observable from these events",
    pairing_health:"not established from these events"
  }};
}

function selfTest(){
  const line=(n,s)=>`<GCF  000063 TS_10_${String(n).padStart(10,"0")}>${s};`;
  const fixture=[
    line(1,"CTRL REGC BSSService CALL=BSS_A2DP_Start"),
    line(2,"RESP MediaCtrl:1 BSS_A2DP_Connect result=BSS_A2DP_OK"),
    line(3,"RESP MediaCtrl:2 BSS_A2DP_Configure result=BSS_A2DP_OK"),
    line(4,"RESP MediaCtrl:3 BSS_A2DP_Start result=BSS_A2DP_OK"),
    line(5,"EVNT MediaRmPlayer1 NAME=MEDIAPLAYER_EV_CONNECTIONSTATE connection_state=CONNECTION_STATE_CONNECTED output=DECODED"),
    line(6,"RESP MediaCtrl:4 BSS_AVRCP_Connect result=BSS_AVRCP_ERROR reason='BSS_AVRCP_REASON_NO_RESOURCES'"),
    line(7,"EVNT MediaRmPlayer1 NAME=MEDIAPLAYER_EV_CONNECTIONSTATE connection_state=CONNECTION_STATE_DISCONNECTED output=DECODED"),
    line(8,"CALL BluetoothMOCCADevice:6 BSS_GAP_ConnectionHistoryEntryRemove address='' service='A2DP_SOURCE'"),
    line(9,"CTRL ERRO BSSChannel MSG='ExecConnectionHistoryEntryRemove(): CH_deleteDevice() for service list failed.'"),
    line(10,"RESP BluetoothMOCCADevice:6 BSS_GAP_ConnectionHistoryEntryRemove error=BSS_GAP_ERROR_DEFAULT"),
    line(11,"CALL BluetoothMOCCADevice:8 BSS_GAP_ConnectionHistoryEntryRemove address='' service='A2DP_SOURCE'"),
    line(12,"RESP BluetoothMOCCADevice:8 BSS_GAP_ConnectionHistoryEntryRemove error=BSS_GAP_ERROR_DEFAULT"),
    line(13,"CTRL ERRO BSSChannel MSG='callAvrcpRejectCb(): error when parsing localChannelRole.'")
  ].join("\r\n");
  const r=analyze(fixture),c=r.counts;
  const checks=[
    c.gcf_records===13,c.a2dp_connect_ok===1,c.a2dp_configure_ok===1,c.a2dp_start_ok===1,c.media_connected===1,c.media_disconnected===1,c.avrcp_no_resources===1,c.avrcp_role_parse_errors===1,c.history_remove_calls===2,c.history_empty_address_calls===2,c.history_remove_error_responses===2,c.history_delete_errors===1,r.assessment.history_retry_pattern_observed,analyze("").counts.gcf_records===0,!analyze("").assessment.a2dp_start_observed, r.assessment.audible_playback==="not observable from these events"
  ];
  if(checks.some(x=>!x))throw Error("self-test failed: "+JSON.stringify(checks));
  return checks.length;
}

if (require.main === module) {
  const fs = require("node:fs");
  const args = process.argv.slice(2);
  if (args.length === 1 && args[0] === "--self-test") {
    console.log(selfTest() + " checks passed");
  } else if (!args.length) {
    console.error("Usage: node tools/bt_trace_report.js <trace.log> [trace.log ...] | --self-test");
    process.exitCode = 2;
  } else {
    try {
      const reports = args.map((file, i) => ({input_index: i + 1, ...analyze(fs.readFileSync(file, "utf8"))}));
      console.log(JSON.stringify(reports, null, 2));
    } catch (err) {
      console.error("Unable to read a supplied trace file.");
      process.exitCode = 1;
    }
  }
}
module.exports = {analyze, selfTest};
