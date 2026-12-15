extends SceneTree
const BossReward=preload("res://scripts/boss_reward.gd")
const HUD=preload("res://scripts/hud.gd")
const TIMES: Array=[0.0,1.79,1.8,1.99,2.0,3.59,3.6,7.19]
const BG=Color("14202b")
class Board extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(0,0,1600,960),BG)
		var reward: Dictionary=BossReward.create("DEVILCLAW",10000,32)
		for index in range(TIMES.size()):
			var offset:=Vector2((index%4)*400,(index/4)*480)
			draw_set_transform(offset)
			draw_string(ThemeDB.fallback_font,Vector2(20,30),"%.2fs"%TIMES[index],HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color.WHITE)
			HUD.draw_boss_reward(self,reward,TIMES[index])
		draw_set_transform(Vector2.ZERO)
func _initialize() -> void:call_deferred("run")
func run() -> void:
	root.content_scale_size=Vector2i(1600,960);root.size=Vector2i(1600,960)
	var board=Board.new();root.add_child(board)
	await process_frame;await RenderingServer.frame_post_draw
	var pixels: Image=root.get_texture().get_image()
	var failures: int=0;var checks: int=0
	for index in range(TIMES.size()):
		var offset:=Vector2i((index%4)*400,(index/4)*480)
		for row in range(4):
			var y: int=[198,232,260,294][row]
			var white: int=0;var green: int=0
			for py in range(y,y+20):
				for px in range(30,370):
					var color: Color=pixels.get_pixelv(offset+Vector2i(px,py))
					if color.r>0.8 and color.g>0.8 and color.b>0.8:white+=1
					elif color.g>0.5 and color.g>color.r+0.05 and color.g>color.b+0.05:green+=1
			var visible: bool=TIMES[index]>=[0.0,1.8,2.0,3.6][row]
			var ok: bool=(white>0 and (green>0 if row>0 else green==0)) if visible else white==0 and green==0
			checks+=1
			if not ok:failures+=1;push_error("wrong row timing/color at%.2fs row%d"%[TIMES[index],row])
		checks+=1
		if pixels.get_pixelv(offset+Vector2i(30,190))!=BG:failures+=1;push_error("reward must not shade the background")
	if not OS.get_cmdline_user_args().is_empty():pixels.save_png(OS.get_cmdline_user_args()[0])
	board.queue_free();await process_frame
	print("RESULT: %d checks, %d failures"%[checks,failures]);quit(0 if failures==0 else 1)
