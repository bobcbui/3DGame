extends RefCounted

const CREDIT_LIMIT := 600
const OPENING_FUNDS := [248, 322, 218, 286]

var _story := -1
var _first_day := 1
var _last_day := 1
var _last_payday := 0
var _entries: Array = []
var _bills: Array = []
var _messages: Array = []


func initialize(story_id: int, day: int, legacy_earnings: int = 0) -> void:
	_story = clampi(story_id, 0, OPENING_FUNDS.size() - 1)
	_first_day = maxi(day, 1)
	_last_day = _first_day
	_last_payday = _first_day - 1
	_entries.clear()
	_bills.clear()
	_messages.clear()
	_record(_first_day, "原有储蓄", OPENING_FUNDS[_story], "opening")
	if legacy_earnings > 0:
		_record(_first_day, "往日配送收入结转", legacy_earnings, "income")
	_record(_first_day, "巷口豆浆铺 · 早饭", -8, "expense")
	_record(_first_day, "车棚停车费", -4, "expense")
	_card_statement(_first_day)
	_parent_statement(_first_day)
	if _story == 0 or _story == 2:
		_school_statement(_first_day)
	elif _story == 1:
		_issue("care-%d" % day, "care", "外婆的照护费", 120, _first_day + 3, _first_day,
			"张阿姨 · 社区照护站", "外婆今天精神挺好，还跟我一起去楼下散了步。这期照护费用是 %d 元，第 %d 天前后结清就好。")
	else:
		_issue("medicine-%d" % day, "medical", "自己的续药费", 126, _first_day + 3, _first_day,
			"槐安药房", "你提前订的那份药已到店。续药费用 %d 元，请在第 %d 天结束前来店结清。")


func _card_statement(day: int) -> void:
	_issue("card-%d" % day, "card", "信用卡账单", 96, day + 1, day,
		"街坊银行", "本期信用卡账单已出，合计 %d 元，还款日为第 %d 天。明细已放在你的人生账本里。")


func _parent_statement(day: int) -> void:
	_issue("parent-%d" % day, "medical", "妈妈的医药费", 88, day + 4, day,
		"妈妈", "社区药房把这次的药费记下了，一共 %d 元，第 %d 天到期。清单我发给你了，骑车慢一点。")


func _school_statement(day: int) -> void:
	var sender := "小禾幼儿园 · 林老师" if _story == 0 else "春和学校 · 周老师"
	var title := "女儿的学费" if _story == 0 else "儿子的学费"
	_issue("school-%d" % day, "school", title, 156, day + 2, day, sender,
		"家长您好，孩子本期学费为 %d 元，请在第 %d 天结束前缴纳。缴费后我会核对班里的名单。")


func _issue(id: String, kind: String, title: String, amount: int, due: int, day: int, sender: String, template: String) -> void:
	_bills.append({"id": id, "kind": kind, "title": title, "amount": amount, "due_day": due, "paid": false})
	_send(day, sender, title, template % [amount, due], id, id + "-notice")


func _send(day: int, sender: String, subject: String, body: String, bill_id: String, id: String) -> void:
	_messages.append({"id": id, "sender": sender, "subject": subject, "body": body,
		"day": day, "read": false, "bill_id": bill_id})


func advance_to(day: int) -> void:
	if _story < 0 or day <= _last_day:
		return
	for date in range(_last_day + 1, day + 1):
		var elapsed := date - _first_day
		if elapsed % 28 == 0:
			_card_statement(date)
			if _story == 0 or _story == 2:
				_school_statement(date)
		if elapsed % 14 == 0:
			_parent_statement(date)
		for bill: Dictionary in _bills:
			if bill.paid:
				continue
			var due: int = bill.due_day
			if date == due or date == due + 1:
				var subject := "今日到期" if date == due else "账单已逾期"
				_send(date, "账本提醒", "%s · %s" % [subject, bill.title],
					"「%s」的到期日是第 %d 天，尚有 %d 元待支付。可以在「人生」中查看或结清。" % [bill.title, due, bill.amount],
					bill.id, "%s-reminder-%d" % [bill.id, date])
	_last_day = day


func _record(day: int, title: String, amount: int, kind: String) -> void:
	_entries.append({"day": day, "title": title, "amount": amount, "kind": kind})


func credit_pay(day: int, amount: int) -> void:
	if _story < 0 or day <= _last_payday or day < _last_day or amount <= 0:
		return
	advance_to(day)
	_record(day, "第 %d 天配送收入" % day, amount, "income")
	_last_payday = day


func _savings() -> int:
	var result := 0
	for entry: Dictionary in _entries:
		result += int(entry.amount)
	return result


func _unpaid(loans_only: bool = false) -> int:
	var result := 0
	for bill: Dictionary in _bills:
		if not bill.paid and (not loans_only or bill.kind == "loan"):
			result += int(bill.amount)
	return result


func borrow(day: int, amount: int) -> String:
	if _story < 0 or day < _last_day:
		return "请打开当天的人生账本。"
	if amount != 100 and amount != 300:
		return "本次可借 100 元或 300 元。"
	if _unpaid(true) + amount > CREDIT_LIMIT:
		return "剩余借款额度不足，请先偿还一笔借款。"
	advance_to(day)
	var id := "loan-%d-%d" % [day, _bills.size()]
	_record(day, "周转借款到账", amount, "loan")
	_issue(id, "loan", "周转借款还款", amount, day + 3, day, "街坊互助社",
		"%d 元周转款已存入你的储蓄。这笔借款免息，第 %d 天到期，可提前归还。")
	return "已借入 %d 元，第 %d 天到期。" % [amount, day + 3]


func pay_bill(day: int, id: String) -> String:
	if _story < 0 or day < _last_day:
		return "请打开当天的人生账本。"
	for bill: Dictionary in _bills:
		if bill.id != id:
			continue
		if bill.paid:
			return "这笔账单已经结清。"
		if _savings() < int(bill.amount):
			return "储蓄不足，还差 %d 元。" % [int(bill.amount) - _savings()]
		advance_to(day)
		bill.paid = true
		_record(day, bill.title, -int(bill.amount), "repayment" if bill.kind == "loan" else "expense")
		return "已支付 %d 元，%s已结清。" % [bill.amount, bill.title]
	return "未找到这笔账单。"


func read_message(id: String) -> void:
	for message: Dictionary in _messages:
		if message.id == id:
			message.read = true
			return


func unread_count() -> int:
	var count := 0
	for message: Dictionary in _messages:
		if not message.read:
			count += 1
	return count


func snapshot(day: int) -> Dictionary:
	var bills := _bills.duplicate(true)
	for bill: Dictionary in bills:
		if bill.paid:
			bill["status"] = "paid"
		elif day > int(bill.due_day):
			bill["status"] = "overdue"
		elif day == int(bill.due_day):
			bill["status"] = "today"
		else:
			bill["status"] = "upcoming"
	bills.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.paid != b.paid:
			return not a.paid
		return int(a.due_day) < int(b.due_day))
	var entries := _entries.duplicate(true)
	entries.reverse()
	var messages := _messages.duplicate(true)
	messages.reverse()
	var debt := _unpaid(true)
	var savings := _savings()
	var payables := _unpaid()
	return {"savings": savings, "debt": debt, "net": savings - payables,
		"payables": payables, "credit_left": CREDIT_LIMIT - debt, "bills": bills,
		"entries": entries, "messages": messages}


func serialize() -> Dictionary:
	return {"version": 1, "story": _story, "first_day": _first_day, "last_day": _last_day,
		"last_payday": _last_payday, "entries": _entries.duplicate(true),
		"bills": _bills.duplicate(true), "messages": _messages.duplicate(true)}


func restore(data: Dictionary) -> bool:
	# Verify a complete save before replacing the current book.
	if not _has_types(data, {"version": TYPE_INT, "story": TYPE_INT, "first_day": TYPE_INT,
			"last_day": TYPE_INT, "last_payday": TYPE_INT, "entries": TYPE_ARRAY, "bills": TYPE_ARRAY, "messages": TYPE_ARRAY}):
		return false
	if data.version != 1 or data.story < 0 or data.story >= OPENING_FUNDS.size() or data.first_day < 1 or data.last_day < data.first_day:
		return false
	if data.last_payday < data.first_day - 1 or data.last_payday > data.last_day or data.entries.is_empty():
		return false
	var balance := 0
	for entry in data.entries:
		if not _has_types(entry, {"day": TYPE_INT, "amount": TYPE_INT, "title": TYPE_STRING, "kind": TYPE_STRING}):
			return false
		if entry.day < data.first_day or entry.day > data.last_day:
			return false
		balance += int(entry.amount)
		if balance < 0:
			return false
	var bill_ids := {}
	var outstanding_loans := 0
	for bill in data.bills:
		if not _has_types(bill, {"id": TYPE_STRING, "title": TYPE_STRING, "amount": TYPE_INT,
				"kind": TYPE_STRING, "due_day": TYPE_INT, "paid": TYPE_BOOL}):
			return false
		if bill.id.is_empty() or bill_ids.has(bill.id) or bill.amount <= 0 or bill.due_day < data.first_day:
			return false
		bill_ids[bill.id] = true
		if bill.kind == "loan" and not bill.paid:
			outstanding_loans += int(bill.amount)
	if outstanding_loans > CREDIT_LIMIT:
		return false
	var message_ids := {}
	for message in data.messages:
		if not _has_types(message, {"id": TYPE_STRING, "sender": TYPE_STRING, "subject": TYPE_STRING,
				"body": TYPE_STRING, "day": TYPE_INT, "read": TYPE_BOOL, "bill_id": TYPE_STRING}):
			return false
		if not bill_ids.has(message.bill_id) or message_ids.has(message.id) or message.day < data.first_day or message.day > data.last_day:
			return false
		message_ids[message.id] = true
	_story = data.story
	_first_day = data.first_day
	_last_day = data.last_day
	_last_payday = data.last_payday
	_entries = data.entries.duplicate(true)
	_bills = data.bills.duplicate(true)
	_messages = data.messages.duplicate(true)
	return true


func _has_types(row: Variant, types: Dictionary) -> bool:
	if typeof(row) != TYPE_DICTIONARY:
		return false
	for key in types:
		if not row.has(key) or typeof(row[key]) != types[key]:
			return false
	return true
