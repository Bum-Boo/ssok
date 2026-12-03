class_name KitConfirm
extends KitModal

signal confirmed

var confirm_button: KitButton
var cancel_button: KitButton
var _message: Label
var dialog_text: String:
	get:
		return _message.text
	set(value):
		_message.text = value


static func create_confirmation(title: String, message: String = "", accept: String = "Confirm") -> KitConfirm:
	var dialog := KitConfirm.new()
	dialog.setup(title)
	dialog._message = Kit.label(message)
	dialog._message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog.body.add_child(dialog._message)
	dialog.cancel_button = Kit.button("Cancel", "", &"ghost")
	dialog.cancel_button.pressed.connect(dialog.close)
	dialog.actions.add_child(dialog.cancel_button)
	dialog.confirm_button = Kit.button(accept, "", &"primary")
	dialog.confirm_button.pressed.connect(func() -> void:
		dialog.close()
		dialog.confirmed.emit())
	dialog.actions.add_child(dialog.confirm_button)
	return dialog


func ask() -> void:
	present(Vector2(420 * SsokTheme.ui_scale, 0), confirm_button)
