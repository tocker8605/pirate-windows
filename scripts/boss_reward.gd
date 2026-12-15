extends RefCounted
## Immutable defeat snapshot and prepared text runs; drawing only checks reveal time.
const BOSS_SHOW_SECONDS: float=1.8
const TIME_SHOW_SECONDS: float=2.0
const TOTAL_SHOW_SECONDS: float=3.6
const TITLE_Y: float=198
const BOSS_Y: float=232
const TIME_Y: float=260
const TOTAL_Y: float=TIME_Y+(BOSS_Y-TITLE_Y)
const CHARACTER_WIDTH: float=10
static func create(name: String,boss_bonus: int,seconds: int) -> Dictionary:
	var time_rate: int=int(boss_bonus*0.02)
	var time_bonus: int=seconds*time_rate
	var total: int=boss_bonus+time_bonus
	var title: String=name+" DESTROYED"
	var rows: Array=[]
	var specifications: Array=[
		[BOSS_SHOW_SECONDS,BOSS_Y,[["BOSS ",false],[str(boss_bonus),true]]],
		[TIME_SHOW_SECONDS,TIME_Y,[["TIME ",false],[str(seconds),true],[" X ",false],[str(time_rate),true]]],
		[TOTAL_SHOW_SECONDS,TOTAL_Y,[["TOTAL BONUS ",false],[str(total),true]]]
	]
	for specification in specifications:
		var length: int=0
		for segment in specification[2]:length+=str(segment[0]).length()
		var pos:=Vector2((400-length*CHARACTER_WIDTH)/2,float(specification[1]))
		var runs: Array=[]
		for segment in specification[2]:
			runs.append({"text":str(segment[0]),"green":bool(segment[1]),"pos":pos})
			pos.x+=str(segment[0]).length()*CHARACTER_WIDTH
		rows.append({"show_seconds":float(specification[0]),"runs":runs})
	return {"name":name,"boss_bonus":boss_bonus,"seconds":seconds,"time_rate":time_rate,"time_bonus":time_bonus,"total":total,
		"title":title,"title_pos":Vector2((400-title.length()*CHARACTER_WIDTH)/2,TITLE_Y),"rows":rows}
