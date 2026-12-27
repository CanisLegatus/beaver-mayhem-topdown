extends RefCounted
## Harbor-local supply and cargo manifest. Runtime owner supplies the city
## destination and a verified settlement callback; a quote never mutates funds.
const PORT_ID:="north-harbor-authority"
const GEAR:={"pots":[90,"Крабовая ловушка"],"sonar":[260,"Эхолот с картографией"],"thermal":[125,"Морской термометр"]}
const SHIPS:={"kutter":[420,160,"Катер «Северок»"],"trawler":[1900,330,"Траулер «Чайка»"]}
const SPECIES:={"fish":[8,"Рыба"],"crab":[26,"Краб"]}
const NEED:={"fish":90.,"crab":45.}
var seed_value:=1
var clock:=0.
var city_stock:=40.
var wallet:=960
var vessel_id:="kutter"
var fuel:=65.
var hull:=88.
var tank_level:=0
var gear:Dictionary={"pots":0,"sonar":0,"thermal":0}
var hold:Dictionary={"fish":0.,"crab":0.}
var inventory:Dictionary={"fish":18.,"crab":6.}
var contract:Dictionary={}
var cargo:Dictionary={}
var report:="Биржа ждёт первую швартовку."
var voyage_id:=0
var last_return:=0
var route_id:=""
var city_reader:Callable
var city_settler:Callable

func tick(dt:float)->void:
 clock+=maxf(0.,dt)
 if city_reader.is_valid():
  var stock:Variant=city_reader.call()
  if (stock is float or stock is int) and is_finite(float(stock)):city_stock=clampf(float(stock),0.,100.)
 if not cargo.is_empty() and clock>=float(cargo.eta):
  var amount:=float(cargo.kg)*.12
  var ok:bool=city_settler.call(route_id,amount) if city_settler.is_valid() else true
  if ok:
   if not city_reader.is_valid():city_stock=clampf(city_stock+amount,0.,100.)
   report="Партия доехала до города: %.0f кг."%float(cargo.kg)
  else:
   inventory[cargo.species]+=float(cargo.kg)
   report="Поставка возвращена: покупатель недоступен."
  cargo.clear()

func quote(species:String)->int:
 if not SPECIES.has(species):return 0
 var phase:=floori(clock/90.)
 var pulse:=float(posmod(hash([seed_value,species,phase]),19)-9)*.01
 var demand:=1.48-.63*city_stock/100.
 var saturation:=clampf(1.0-float(inventory[species])/(float(NEED[species])*2.),.57,1.0)
 return maxi(1,roundi(float(SPECIES[species][0])*demand*saturation*(1.+pulse)))

func sell(species:String,kg:float)->int:
 if not SPECIES.has(species) or not is_finite(kg) or kg<=0. or kg>float(hold[species]):return 0
 var price:=quote(species)*kg
 var value:=floori(price)
 if value<1:return 0
 hold[species]-=kg;inventory[species]+=kg;wallet+=value
 report="Продано %.1f кг · +$%d."%[kg,value];return value

func order_contract(species:String)->bool:
 if not SPECIES.has(species) or not contract.is_empty():return false
 var amount:=12. if species=="fish" else 6.
 contract={"species":species,"kg":amount,"reward":ceili(amount*quote(species)*1.32),"deadline":clock+480.0}
 report="Контракт подписан на %.0f кг."%amount;return true

func complete_contract()->bool:
 if contract.is_empty():return false
 if clock>float(contract.deadline):contract.clear();report="Срок контракта истёк.";return false
 var k:String=contract.species;var kg:=float(contract.kg)
 if hold[k]<kg:return false
 hold[k]-=kg;inventory[k]+=kg;wallet+=int(contract.reward);contract.clear()
 report="Партия принята по фиксированной цене контракта.";return true

func ship_cargo(species:String,kg:float)->bool:
 if not SPECIES.has(species) or not cargo.is_empty() or not is_finite(kg) or kg<10. or kg>float(inventory[species]):return false
 if city_reader.is_valid() and (route_id.is_empty() or not city_settler.is_valid()):return false
 inventory[species]-=kg;cargo={"species":species,"kg":kg,"eta":clock+35.0}
 report="Рефрижератор вышел на маршрут.";return true

func capacity()->float:return float(SHIPS[vessel_id][1])+float(tank_level)*35.
func repair()->bool:
 var amount:=ceili((100.-hull)*2.8)
 if amount<1 or wallet<amount:return false
 wallet-=amount;hull=100.;report="Корпус отремонтирован.";return true

func refuel(liters:float)->bool:
 if not is_finite(liters) or liters<=0.:return false
 var qty:=minf(liters,capacity()-fuel);var cost:=ceili(qty*2.4)
 if cost<1 or wallet<cost:return false
 wallet-=cost;fuel+=qty;report="Заправлено %.0f л."%qty;return true

func buy_ship(key:String)->bool:
 if not SHIPS.has(key) or vessel_id==key:return false
 var cost:=int(SHIPS[key][0])
 if wallet<cost:return false
 wallet-=cost;vessel_id=key;tank_level=0;hull=100.;fuel=minf(40.,capacity())
 report="Судно принято по акту.";return true

func tank_upgrade()->bool:
 var cost:=190+120*tank_level
 if tank_level>=3 or wallet<cost:return false
 wallet-=cost;tank_level+=1;report="Установлен дополнительный бак.";return true

func buy_equipment(key:String)->bool:
 if not GEAR.has(key) or int(gear[key])>=(8 if key=="pots" else 1):return false
 var cost:=int(GEAR[key][0])
 if wallet<cost:return false
 wallet-=cost;gear[key]+=1;report="Оборудование оформлено: %s."%GEAR[key][1];return true

func departure_block()->String:
 if last_return!=voyage_id:return "Предыдущий рейс ещё не завершён."
 if fuel<=4.:return "В баке %.1f л. Нужно больше 4 л; выдача топлива на втором этаже."%fuel
 if hull<=18.:return "Корпус %d%%. Перед выходом нужно отремонтировать судно на верфи второго этажа."%roundi(hull)
 return ""

func depart()->Dictionary:
 if not departure_block().is_empty():return {}
 voyage_id+=1
 return {"voyage_id":voyage_id,"port_id":PORT_ID,"vessel_id":vessel_id,"fuel_capacity":capacity(),"fuel":fuel,"hull":hull,"berth":Vector2.ZERO,"weather_seed":seed_value+voyage_id,"gear":gear.duplicate(),"price_per_kg":quote("fish")}

func abort_voyage()->void:
 last_return=voyage_id

func return_voyage(result:Dictionary)->bool:
 if last_return>=voyage_id or int(result.get("voyage_id",voyage_id))!=voyage_id:return false
 var new_fuel:=float(result.get("fuel",-1.));var new_hull:=float(result.get("hull",-1.))
 if not is_finite(new_fuel) or not is_finite(new_hull) or new_fuel<0. or new_hull<0.:return false
 var species:Variant=result.get("catch_by_species",result.get("species",{}))
 if not species is Dictionary:return false
 var landed:Dictionary={}
 for key in species:
  var group:="crab" if "crab" in String(key).to_lower() else "fish"
  var units:Variant=species[key]
  if units is Dictionary:units=units.get("kg",-1.)
  if not (units is float or units is int) or not is_finite(float(units)) or float(units)<0.:return false
  landed[group]=float(landed.get(group,0.))+float(units)
 var mass:=float(result.get("catch_kg",0.))
 if not is_finite(mass) or mass<0.:return false
 if landed.is_empty():landed.fish=mass
 elif absf(float(landed.get("fish",0.))+float(landed.get("crab",0.))-mass)>.1:return false
 fuel=clampf(new_fuel,0.,capacity());hull=clampf(new_hull,0.,100.);last_return=voyage_id
 for k in landed:hold[k]+=float(landed[k])
 report="Швартовка завершена. В трюм поступило %.1f кг."%mass
 return true
