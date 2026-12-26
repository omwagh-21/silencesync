import re
from typing import Dict, Any, List, Optional
from datetime import datetime

from ..models.chat_models import ChatRequest, ChatResponse, ActionPayload
from ..models.schedule_models import TimeScheduleDto
from ..services.conversation_service import conversation_service, UserSession
from ..services.nlp_service import nlp_service
from ..services.llm_service import llm_service
from ..utils.date_time_parser import parse_time_range, parse_sound_mode, parse_relative_extension_minutes, get_now_ist
from ..utils.validators import format_time_12h, format_days_label, validate_time_schedule

class IntentService:
    async def process_chat(self, request: ChatRequest) -> ChatResponse:
        session = conversation_service.get_or_create_session(request.userId, request.sessionId)
        session.add_message("user", request.message)
        
        user_text = request.message.strip()
        lower_text = user_text.lower()
        now_ist = get_now_ist()

        # -------------------------------------------------------------
        # 1. Handle Explicit Confirmation ("Yes", "Confirm", "Do it")
        # -------------------------------------------------------------
        is_yes = lower_text in ["yes", "yep", "yeah", "confirm", "sure", "ok", "proceed", "do it"] or request.isConfirmed
        is_no = lower_text in ["no", "nope", "cancel", "stop", "nevermind"]

        if is_no and (session.waiting_for_confirmation or session.pending_intent):
            session.clear_pending()
            bot_text = "Action cancelled. Let me know if you need help with anything else!"
            session.add_message("bot", bot_text)
            return ChatResponse(
                botResponse=bot_text,
                intent="cancel",
                extractedEntities={},
                missingInformation=[],
                confirmationRequired=False,
                action=None
            )

        if is_yes and session.waiting_for_confirmation and session.pending_action:
            action_data = session.pending_action
            session.clear_pending()
            bot_text = f"✅ Action confirmed! Your schedule routine has been scheduled successfully."
            session.add_message("bot", bot_text)
            return ChatResponse(
                botResponse=bot_text,
                intent="action_confirmed",
                extractedEntities=action_data.get("data", {}),
                missingInformation=[],
                confirmationRequired=False,
                action=ActionPayload(
                    type=action_data.get("type", "create_schedule"),
                    data=action_data.get("data")
                ),
                structuredJson=action_data.get("data", {})
            )

        # -------------------------------------------------------------
        # 1.1 Handle Confirmation of Image Timetable Schedules
        # -------------------------------------------------------------
        if is_yes and session.has_image_context() and session.image_context.get("schedules"):
            schedules = session.image_context.get("schedules", [])
            count = len(schedules)
            session.clear_pending()
            bot_text = f"✅ Confirmed! Successfully scheduled {count} silent routine(s) from your timetable into SilentSync."
            session.add_message("bot", bot_text)
            return ChatResponse(
                botResponse=bot_text,
                intent="timetable_confirmed",
                extractedEntities={"count": count},
                missingInformation=[],
                confirmationRequired=False,
                action=ActionPayload(
                    type="create_multiple_schedules",
                    data={"schedules": schedules}
                ),
                structuredJson={"schedules": schedules}
            )

        # -------------------------------------------------------------
        # 2. Check for Pending Multi-turn Slot Filling
        # -------------------------------------------------------------
        if session.pending_intent == "create_schedule" and not session.waiting_for_confirmation:
            # User might be supplying the missing time: "10 AM to 12 PM"
            time_range = parse_time_range(user_text)
            if time_range:
                start_h, start_m, end_h, end_m = time_range
                slots = session.pending_slots
                slots["startHour"] = start_h
                slots["startMinute"] = start_m
                slots["endHour"] = end_h
                slots["endMinute"] = end_m
                slots["startTime"] = f"{start_h:02d}:{start_m:02d}"
                slots["endTime"] = f"{end_h:02d}:{end_m:02d}"

                mode = slots.get("mode", "SILENT")
                day_label = slots.get("day", "tomorrow")
                time_display = f"{format_time_12h(start_h, start_m)} to {format_time_12h(end_h, end_m)}"

                session.waiting_for_confirmation = True
                session.pending_action = {
                    "type": "create_schedule",
                    "data": {
                        "title": slots.get("title", "Quiet Routine"),
                        "startHour": start_h,
                        "startMinute": start_m,
                        "endHour": end_h,
                        "endMinute": end_m,
                        "repeatDays": slots.get("repeatDays", [1, 2, 3, 4, 5]),
                        "mode": mode,
                        "isEnabled": True,
                    }
                }

                bot_text = f"You want **{mode.capitalize()} mode** {day_label} from **{time_display}**. Confirm?"
                session.add_message("bot", bot_text)
                return ChatResponse(
                    botResponse=bot_text,
                    intent="create_schedule",
                    extractedEntities=slots,
                    missingInformation=[],
                    confirmationRequired=True,
                    action=None,
                    structuredJson=session.pending_action["data"]
                )

        # -------------------------------------------------------------
        # 3. Classify Intent using Rule-Based NLP first
        # -------------------------------------------------------------
        intent = nlp_service.classify_intent(user_text)

        # -------------------------------------------------------------
        # 4. Process Recognized Intent
        # -------------------------------------------------------------
        if intent == "greeting":
            bot_text = "👋 Hello! I am SilentSync AI. How can I help you manage your quiet routines, schedules, or sound profiles today?"
            session.add_message("bot", bot_text)
            return ChatResponse(botResponse=bot_text, intent=intent, extractedEntities={}, missingInformation=[])

        if intent == "help":
            bot_text = (
                "🤖 **SilentSync AI Capabilities:**\n\n"
                "• **Create Routine**: *'Silence my phone tomorrow from 10 AM to 12 PM'*\n"
                "• **Weekly Schedule**: *'Keep my phone on vibrate every Monday from 9 AM to 1 PM'*\n"
                "• **View Schedules**: *'Show today's schedules'* or *'What is my next lecture?'*\n"
                "• **Change Sound**: *'Set sound to silent'* or *'Switch to vibrate'*\n"
                "• **Update Routine**: *'Change Monday's schedule to 10 AM to 2 PM'*\n"
                "• **Delete Routine**: *'Delete Monday's schedule'*\n"
                "• **Upload Timetable**: Upload an image to auto-detect and schedule classes!"
            )
            session.add_message("bot", bot_text)
            return ChatResponse(botResponse=bot_text, intent=intent, extractedEntities={}, missingInformation=[])

        if intent == "change_mode":
            mode = parse_sound_mode(user_text)
            bot_text = f"Switching device sound profile to **{mode}** mode."
            session.add_message("bot", bot_text)
            return ChatResponse(
                botResponse=bot_text,
                intent="change_mode",
                extractedEntities={"mode": mode},
                missingInformation=[],
                action=ActionPayload(type="set_sound_mode", data={"mode": mode}),
                structuredJson={"mode": mode}
            )

        if intent == "select_location":
            loc_data = nlp_service.extract_location_entities(user_text)
            loc_name = loc_data["name"]
            mode = loc_data["mode"]
            bot_text = f"📍 Selected location **{loc_name}**! Geofence is active with **{mode}** mode."
            session.add_message("bot", bot_text)
            return ChatResponse(
                botResponse=bot_text,
                intent="select_location",
                extractedEntities=loc_data,
                missingInformation=[],
                action=ActionPayload(type="select_location", data=loc_data),
                structuredJson=loc_data
            )

        if intent == "create_meeting":
            meeting_data = nlp_service.extract_meeting_entities(user_text)
            start_h = meeting_data.get("startHour", 10)
            start_m = meeting_data.get("startMinute", 0)
            end_h = meeting_data.get("endHour", 11)
            end_m = meeting_data.get("endMinute", 0)
            mode = meeting_data.get("mode", "SILENT")
            time_display = f"{format_time_12h(start_h, start_m)} to {format_time_12h(end_h, end_m)}"
            title = meeting_data.get("title", "Calendar Meeting")
            date_display = meeting_data.get("formattedDate", "Today")

            action_data = {
                "title": title,
                "year": meeting_data.get("year"),
                "month": meeting_data.get("month"),
                "day": meeting_data.get("day"),
                "startHour": start_h,
                "startMinute": start_m,
                "endHour": end_h,
                "endMinute": end_m,
                "startTimeIso": meeting_data.get("startTimeIso"),
                "endTimeIso": meeting_data.get("endTimeIso"),
                "location": meeting_data.get("location", "Google Meet"),
                "mode": mode,
            }

            bot_text = f"📅 Meeting **'{title}'** scheduled for **{date_display}** ({time_display}, {mode.capitalize()} mode). Saved to your **Meetings** tab!"
            session.add_message("bot", bot_text)
            return ChatResponse(
                botResponse=bot_text,
                intent="create_meeting",
                extractedEntities=action_data,
                missingInformation=[],
                action=ActionPayload(type="create_meeting", data=action_data),
                structuredJson=action_data
            )

        if intent == "create_schedule":
            entities = nlp_service.extract_schedule_entities(user_text)
            missing = []
            if "startHour" not in entities or "endHour" not in entities:
                missing = ["start_time", "end_time"]
                session.pending_intent = "create_schedule"
                session.pending_slots = entities
                session.waiting_for_confirmation = False
                
                day_context = entities.get("day", "tomorrow")
                bot_text = f"Got it. From what time to what time should I set {day_context} to quiet mode?"
                session.add_message("bot", bot_text)
                return ChatResponse(
                    botResponse=bot_text,
                    intent=intent,
                    extractedEntities=entities,
                    missingInformation=missing,
                    confirmationRequired=False
                )

            # Both times are present -> ask for confirmation
            start_h = entities["startHour"]
            start_m = entities["startMinute"]
            end_h = entities["endHour"]
            end_m = entities["endMinute"]
            mode = entities.get("mode", "SILENT")
            day_label = entities.get("day", "scheduled time")
            time_display = f"{format_time_12h(start_h, start_m)} to {format_time_12h(end_h, end_m)}"

            action_data = {
                "title": entities.get("title", "Quiet Routine"),
                "startHour": start_h,
                "startMinute": start_m,
                "endHour": end_h,
                "endMinute": end_m,
                "repeatDays": entities.get("repeatDays", [1, 2, 3, 4, 5]),
                "mode": mode,
                "isEnabled": True,
            }
            session.pending_intent = "create_schedule"
            session.pending_slots = entities
            session.waiting_for_confirmation = True
            session.pending_action = {
                "type": "create_schedule",
                "data": action_data
            }

            bot_text = f"You want **{mode.capitalize()} mode** {day_label} from **{time_display}**. Confirm?"
            session.add_message("bot", bot_text)
            return ChatResponse(
                botResponse=bot_text,
                intent=intent,
                extractedEntities=entities,
                missingInformation=[],
                confirmationRequired=True,
                action=ActionPayload(type="create_schedule", data=action_data),
                structuredJson=action_data
            )

        if intent == "view_schedule":
            schedules = request.existingSchedules or []
            if not schedules:
                bot_text = "📅 You do not have any saved silence routines right now."
            else:
                lines = [f"📅 **Your Saved Routines ({len(schedules)}):**\n"]
                for s in schedules:
                    start_str = format_time_12h(s.startHour, s.startMinute)
                    end_str = format_time_12h(s.endHour, s.endMinute)
                    days_str = format_days_label(s.repeatDays)
                    status = "✅ Enabled" if s.isEnabled else "⏸️ Paused"
                    lines.append(f"• **{s.title}**: {start_str} – {end_str} ({days_str}) ➔ 🔕 {s.mode} ({status})")
                bot_text = "\n".join(lines)
            
            session.add_message("bot", bot_text)
            return ChatResponse(botResponse=bot_text, intent=intent, extractedEntities={}, missingInformation=[])

        if intent == "next_schedule":
            schedules = [s for s in (request.existingSchedules or []) if s.isEnabled]
            if not schedules:
                bot_text = "📅 You don't have any active schedules configured."
            else:
                # Find the next upcoming one today or tomorrow
                current_minutes = now_ist.hour * 60 + now_ist.minute
                current_day = now_ist.weekday() + 1
                
                upcoming = None
                for s in schedules:
                    if current_day in s.repeatDays:
                        start_minutes = s.startHour * 60 + s.startMinute
                        if start_minutes > current_minutes:
                            upcoming = s
                            break
                            
                if not upcoming:
                    upcoming = schedules[0]

                start_str = format_time_12h(upcoming.startHour, upcoming.startMinute)
                end_str = format_time_12h(upcoming.endHour, upcoming.endMinute)
                bot_text = f"🔔 **Next Routine:** **{upcoming.title}** starting at **{start_str}** until **{end_str}** ({upcoming.mode} mode)."
                
            session.add_message("bot", bot_text)
            return ChatResponse(botResponse=bot_text, intent=intent, extractedEntities={}, missingInformation=[])

        if intent == "delete_schedule":
            schedules = request.existingSchedules or []
            target = None
            for s in schedules:
                # Match title or day in text
                if s.title.lower() in lower_text or any(d in lower_text for d in ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]):
                    target = s
                    break
            if not target and schedules:
                target = schedules[0]

            if target:
                action_data = {"id": target.id, "title": target.title}
                session.waiting_for_confirmation = True
                session.pending_action = {"type": "delete_schedule", "data": action_data}
                bot_text = f"Are you sure you want to delete routine **'{target.title}'**?"
                return ChatResponse(
                    botResponse=bot_text,
                    intent=intent,
                    extractedEntities=action_data,
                    missingInformation=[],
                    confirmationRequired=True,
                    action=None
                )
            else:
                bot_text = "No matching routine found to delete."
                return ChatResponse(botResponse=bot_text, intent=intent, extractedEntities={}, missingInformation=[])

        if intent == "update_schedule":
            extend_min = parse_relative_extension_minutes(user_text)
            mode = parse_sound_mode(user_text) if any(m in lower_text for m in ["silent", "vibrate", "normal", "dnd"]) else None
            time_range = parse_time_range(user_text)

            schedules = request.existingSchedules or []
            target = schedules[0] if schedules else None

            if not target:
                bot_text = "No existing routine available to update."
                return ChatResponse(botResponse=bot_text, intent=intent, extractedEntities={}, missingInformation=[])

            update_data = target.dict()
            if extend_min:
                # Add minutes to end time
                new_end_min = target.endMinute + extend_min
                new_end_h = target.endHour + (new_end_min // 60)
                update_data["endHour"] = new_end_h % 24
                update_data["endMinute"] = new_end_min % 60
                bot_text = f"Extended **'{target.title}'** by {extend_min} minutes. Ends at **{format_time_12h(update_data['endHour'], update_data['endMinute'])}**."
            elif time_range:
                start_h, start_m, end_h, end_m = time_range
                update_data["startHour"] = start_h
                update_data["startMinute"] = start_m
                update_data["endHour"] = end_h
                update_data["endMinute"] = end_m
                bot_text = f"Updated **'{target.title}'** to **{format_time_12h(start_h, start_m)} – {format_time_12h(end_h, end_m)}**."
            elif mode:
                update_data["mode"] = mode
                bot_text = f"Changed sound profile for **'{target.title}'** to **{mode}**."
            else:
                bot_text = f"Please specify how you would like to update **'{target.title}'** (e.g. 'to 10 AM to 2 PM' or 'to vibrate')."
                return ChatResponse(botResponse=bot_text, intent=intent, extractedEntities={}, missingInformation=["update_details"])

            action = ActionPayload(type="update_schedule", data=update_data)
            session.add_message("bot", bot_text)
            return ChatResponse(
                botResponse=bot_text,
                intent=intent,
                extractedEntities=update_data,
                missingInformation=[],
                action=action,
                structuredJson=update_data
            )

        # -------------------------------------------------------------
        # 4.9 Handle Follow-Up Questions About Previously Uploaded Image
        # -------------------------------------------------------------
        if session.has_image_context():
            img_ctx = session.image_context or {}
            image_desc = img_ctx.get("description", "")
            ocr_text = img_ctx.get("ocr_text", "")
            doc_type = img_ctx.get("document_type", "Image")
            raw_img = session.image_bytes

            is_image_query = any(
                kw in lower_text for kw in [
                    "image", "photo", "picture", "screenshot", "timetable", "schedule",
                    "routine", "class", "lecture", "room", "hall", "subject", "teacher",
                    "professor", "what", "which", "when", "where", "who", "show", "read",
                    "tell me", "explain", "text", "monday", "tuesday", "wednesday",
                    "thursday", "friday", "saturday", "sunday", "morning", "afternoon", "evening"
                ]
            )

            if is_image_query:
                followup_answer = None
                from .vision_service import vision_service
                if raw_img and len(raw_img) > 0 and await vision_service.is_vision_model_available():
                    try:
                        followup_answer = await vision_service.ask_about_image(raw_img, user_text)
                    except Exception as ve:
                        logger.warning(f"Follow-up VQA error: {ve}")

                if not followup_answer and await llm_service.is_available():
                    followup_answer = await llm_service.generate_with_image_context(
                        prompt=user_text,
                        image_description=image_desc,
                        ocr_text=ocr_text,
                        document_type=doc_type
                    )

                if not followup_answer and ocr_text:
                    matching_lines = [
                        l.strip() for l in ocr_text.splitlines()
                        if any(w in l.lower() for w in lower_text.split() if len(w) > 3)
                    ]
                    if matching_lines:
                        followup_answer = f"Based on your {doc_type}:\n" + "\n".join(f"• {l}" for l in matching_lines[:6])
                    else:
                        followup_answer = f"From your uploaded {doc_type}:\n{image_desc if image_desc else ocr_text[:300]}"

                if followup_answer:
                    session.add_message("bot", followup_answer)
                    return ChatResponse(
                        botResponse=followup_answer,
                        intent="image_followup",
                        extractedEntities={"document_type": doc_type},
                        missingInformation=[],
                        confirmationRequired=False,
                        action=None
                    )

        # -------------------------------------------------------------
        # 5. Fallback to Local/Cloud LLM for complex / conversational phrasing
        # -------------------------------------------------------------
        llm_reply = None
        if await llm_service.is_available():
            system_prompt = (
                "You are SilentSync AI, an expert smartphone silencing, automation, and productivity assistant.\n"
                "Capabilities:\n"
                "- Time Schedules: Create, update, view, or delete silence/vibrate routines.\n"
                "- Calendar Meetings: Schedule meetings on specific dates (e.g. Nov 15, tomorrow, next Monday) with automatic silencing.\n"
                "- Flip to Silence: Detects phone placed face-down on a flat surface to silence ringer.\n"
                "- Emergency Calls Safeguard: Repeat callers (2+ calls within 3-5 min) and VIP contacts bypass silent mode.\n"
                "- Location Geofences: Automatic silence at Library, Office, Hospital, or Classroom.\n"
                "- Alarm Safety: Clarify that Android alarms ring via STREAM_ALARM and are never muted by SilentSync.\n"
                "Provide polite, concise, structured, and helpful responses. Use bolding and emojis cleanly."
            )
            llm_reply = await llm_service.generate(prompt=user_text, system=system_prompt)

        if not llm_reply:
            # Deterministic multi-persona intelligent knowledge fallback
            if any(w in lower_text for w in ["thank", "thanks", "appreciate", "great", "awesome"]):
                llm_reply = "😊 **You're very welcome!** I am here 24/7 to keep your phone quiet when it matters and loud when it counts. Let me know what you want to automate next!"
            elif any(w in lower_text for w in ["alarm", "wake", "morning alarm", "subah ka alarm"]):
                llm_reply = (
                    "⏰ **Alarm Guarantee in SilentSync**:\n\n"
                    "Your morning and scheduled alarms will **always ring loudly**! "
                    "Android maintains a separate dedicated audio channel (`STREAM_ALARM`) from notification and ringtone volumes. "
                    "SilentSync only manages ringtones and notification alerts, so your wake-up alarm is 100% safe."
                )
            elif any(w in lower_text for w in ["flip", "table", "face down", "accelerometer"]):
                llm_reply = (
                    "📱 **Flip to Silence Feature**:\n\n"
                    "When enabled, placing your phone face-down on any flat surface (desk, boardroom table, classroom bench) automatically switches your device to **Silent** or **Vibrate** mode. "
                    "Say *'Enable flip to silence'* or *'Flip to vibrate'* to configure it instantly!"
                )
            elif any(w in lower_text for w in ["call", "emergency", "repeat", "urgent", "vip", "whitelist"]):
                llm_reply = (
                    "📞 **Emergency Call Safeguards & VIP Protection**:\n\n"
                    "• **Repeat Call Detection**: If an urgent caller rings 2+ times within 3–5 minutes, SilentSync overrides silence and rings at full volume.\n"
                    "• **VIP Whitelist**: Starred contacts (parents, doctor, boss) always bypass quiet schedules.\n"
                    "Say *'Who can call me?'* or *'Check emergency settings'* to inspect."
                )
            elif any(w in lower_text for w in ["priority", "hierarchy", "levels", "conflict", "precedence"]):
                llm_reply = (
                    "🛡️ **SilentSync 5-Level Priority Hierarchy**:\n\n"
                    "1. **Level 1 (Highest)**: Emergency Override (VIP Starred Contacts & Repeat Callers)\n"
                    "2. **Level 2**: Manual Override (Dashboard quick toggles)\n"
                    "3. **Level 3**: Location Geofencing (Library, Office, Hospital, Classroom)\n"
                    "4. **Level 4**: Calendar Meetings (Google Calendar / Synced Events)\n"
                    "5. **Level 5 (Base)**: Time Schedules (Weekly routines & college timetables)"
                )
            elif any(w in lower_text for w in ["battery", "drain", "power", "ram", "saver"]):
                llm_reply = (
                    "🔋 **Zero-Drain Battery Optimization**:\n\n"
                    "SilentSync does not keep your CPU running in the background. It schedules precise wakeups with Android's system `AlarmManager` and sleeps between triggers, consuming $< 1\\%$ battery per day."
                )
            elif any(w in lower_text for w in ["night shift", "day sleep", "sleep during day", "nurse", "duty"]):
                llm_reply = (
                    "🌙 **Night Shift & Day Sleep Mode**:\n\n"
                    "For nocturnal shift workers (medical staff, engineers):\n"
                    "• Create a quiet routine from **08:00 AM to 04:00 PM** (Silent Mode).\n"
                    "• Emergency Repeat Callers remain active so urgent family calls ring while spam is muted!\n"
                    "• Try saying: *'Schedule silence weekdays 08:30 to 16:30 called Day Sleep'*"
                )
            elif any(w in lower_text for w in ["nap", "pomodoro", "study session", "deep work", "focus"]):
                llm_reply = (
                    "⏱️ **Focus Sessions & Power Naps**:\n\n"
                    "• **Pomodoro**: *'Mute for 25 minutes'*\n"
                    "• **Deep Study**: *'Silence for 45 minutes called Focus'*\n"
                    "• **Power Nap**: *'Silence for 30 minutes'* ensures peaceful rest without alert pings."
                )
            elif any(w in lower_text for w in ["movie", "cinema", "theater", "showtime", "film"]):
                llm_reply = (
                    "🍿 **Cinema & Theater Courtesy**:\n\n"
                    "Movies typically run 2 to 2.5 hours. Say *'Mute for 2 hours called Movie Time'* or *'Schedule silence tonight 7:30 PM to 10:00 PM called Cinema'* to keep theater etiquette without missing post-movie calls."
                )
            elif any(w in lower_text for w in ["prayer", "namaz", "mosque", "temple", "mandir", "church", "meditation"]):
                llm_reply = (
                    "🕊️ **Spiritual & Prayer Focus**:\n\n"
                    "• Say *'Set location Mosque'* or *'Set location Temple'* to auto-mute whenever you enter.\n"
                    "• Or say *'Silence for 45 minutes called Prayer Time'* for immediate quiet during worship."
                )
            elif any(w in lower_text for w in ["namaste", "kaise ho", "kya kar sakte ho", "phone silent karo", "awaz band"]):
                llm_reply = (
                    "🙏 **Namaste! Main SilentSync AI hoon**:\n\n"
                    "Main aapke phone ke sound profiles aur routines ko automate karta hoon:\n"
                    "• 🔕 **Silent / Vibrate Mode**: *'Phone silent kar do'* ya *'Switch to vibrate'*\n"
                    "• 📅 **Schedule Banayein**: *'Kal subah 10 se 12 phone silent rakho'*\n"
                    "• ⏰ **Alarms**: Subah ke alarms bilkul loudly bachenge, chinta mat kijiye!\n"
                    "• 📞 **Emergency Calls**: 2 baar call aane par phone automatically bajega!"
                )
            else:
                llm_reply = (
                    f"Got it! I analyzed your message: *\"{user_text}\"*.\n\n"
                    "Here are quick things I can help you with:\n"
                    "• 📅 **Schedule Routine**: *'Silence tomorrow 10 AM to 12 PM'* or *'Every weekday 9 to 5'*\n"
                    "• 🗓️ **Calendar Meeting**: *'Schedule meeting on 15 November at 3 PM called Team Sync'*\n"
                    "• ⏱️ **Quick Mute**: *'Mute for 1 hour'* or *'Silence for next 30 minutes'*\n"
                    "• 🔕 **Sound Profile**: *'Set sound to silent'*, *'Switch to vibrate'*, or *'Normal'*\n"
                    "• 📱 **Flip to Silence**: *'Turn on flip to silence'* for instant table muting\n"
                    "• 📍 **Location Geofence**: *'Silence at Library'* or *'Set location Office'*"
                )

        session.add_message("bot", llm_reply)
        return ChatResponse(
            botResponse=llm_reply,
            intent="conversational",
            extractedEntities={},
            missingInformation=[]
        )

    async def process_image_chat(self, user_id: str, session_id: str, message: str, 
                                  image_description: str, ocr_text: str, schedules: list) -> ChatResponse:
        """Process a chat message that includes image context."""
        session = conversation_service.get_or_create_session(user_id, session_id)
        
        # Store image context in session
        session.set_image_context(b"", image_description, ocr_text, schedules)
        
        # Build response based on what was found
        response_parts = []
        
        if image_description:
            response_parts.append(f"📸 **Image Analysis:**\n{image_description}")
        
        if ocr_text:
            text_preview = ocr_text[:500] + "..." if len(ocr_text) > 500 else ocr_text
            response_parts.append(f"\n📝 **Extracted Text:**\n```\n{text_preview}\n```")
        
        if schedules:
            response_parts.append(f"\n📅 **Detected {len(schedules)} Schedule(s):**")
            for s in schedules[:10]:
                title = s.get("title", "Class")
                start_h = s.get("startHour", 0)
                start_m = s.get("startMinute", 0)
                end_h = s.get("endHour", 0)
                end_m = s.get("endMinute", 0)
                time_str = f"{format_time_12h(start_h, start_m)} - {format_time_12h(end_h, end_m)}"
                response_parts.append(f"  • **{title}**: {time_str}")
            
            response_parts.append("\n💡 *Say 'confirm' to add these as silence schedules, or ask me anything about the image!*")
        
        if message:
            response_parts.append(f"\n🤖 Regarding your question: *\"{message}\"*")
            # Try to answer using LLM with image context
            if await llm_service.is_available():
                answer = await llm_service.generate_with_image_context(
                    prompt=message, 
                    image_description=image_description,
                    ocr_text=ocr_text
                )
                if answer:
                    response_parts.append(f"\n{answer}")
        
        if not response_parts:
            response_parts.append("I received your image but couldn't extract meaningful information. Please ensure the image is clear and try again.")
        
        bot_text = "\n".join(response_parts)
        session.add_message("user", f"[Image uploaded] {message}")
        session.add_message("bot", bot_text)
        
        action_payload = None
        if schedules:
            action_payload = ActionPayload(
                type="create_multiple_schedules",
                data={"schedules": schedules}
            )
            session.waiting_for_confirmation = True
            session.pending_action = {
                "type": "create_multiple_schedules",
                "data": {"schedules": schedules}
            }

        return ChatResponse(
            botResponse=bot_text,
            intent="image_analysis",
            extractedEntities={"schedules_found": len(schedules), "has_ocr_text": bool(ocr_text)},
            missingInformation=[],
            confirmationRequired=len(schedules) > 0,
            action=action_payload,
            structuredJson={"schedules": schedules} if schedules else {}
        )

intent_service = IntentService()
