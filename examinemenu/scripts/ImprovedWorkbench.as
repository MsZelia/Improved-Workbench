package
{
   import Shared.AS3.Data.BSUIDataManager;
   import Shared.AS3.Data.FromClientDataEvent;
   import Shared.AS3.QuantityMenu;
   import Shared.GlobalFunc;
   import com.adobe.serialization.json.*;
   import com.brokenfunction.json.JsonDecoderAsync;
   import flash.events.*;
   import flash.filters.*;
   import flash.net.*;
   import flash.text.*;
   import flash.ui.*;
   import flash.utils.*;
   
   public class ImprovedWorkbench
   {
      
      public static var Debug:Boolean = false;
      
      public static var DEBUG_SELECTION:Boolean = false;
      
      private static const MAX_CRAFTABLE:uint = 255;
      
      public static const VERSION:String = "1.9.11";
      
      public static const MOD_NAME:String = "ImprovedWorkbench";
      
      public static const CONFIG_FILE_LOCATION:String = "../ImprovedWorkbenchConfig.json";
      
      public static var LEGENDARY_LOAD_FILE_LOCATION:String = "../LegendaryMods.ini";
      
      public static const LEGENDARY_MOD_LOCALIZED:Array = ["LEGENDARY MOD","MODULE LÉGENDAIRE","MÓDULO LEGENDARIO","LEGENDÄRE","MODIFICA LEGGENDARIA","LEGENDARNA MODYFIKACJA","MOD LENDÁRIO","ЛЕГЕНДАРНАЯ МОДИФИКАЦИЯ","レジェンダリーモジュール","전설적인 개조","传奇改装件","傳奇改造配件"];
      
      public static const LEGENDARY_MOD_CURRENTLY_REGEX:* = /(Currently|Aktuell|Actualmente|Valeur actuelle|Attuale|現在|현재|Obecnie|Atualmente|Сейчас|当前|目前).*$/;
      
      public static const LEGENDARY_MOD_ARMOR_REGEX:* = /(ARMOR|Rüstung|Armadura|Armure|Armatura|アーマー|방어구|Pancerz|Броня|БРОНЯ|装甲|裝甲)/i;
      
      public static const LEGENDARY_MOD_POWER_ARMOR_REGEX:* = /(POWER ARMOR|Powerrüstung|Servoarmadura|Armure assistée|Armatura atomica|Armadura Potente|パワーアーマー|파워 아머|Pancerz wspomagany|Силовая броня|动力装甲|動力裝甲)/i;
      
      public static const LEGENDARY_MOD_WEAPONS_REGEX:* = /(WEAPONS|Waffen|Armas|Armes|Armi|武器|무기|UZBROJENIE|BROŃ BIAŁA|Оружие|ОРУЖИЕ)/i;
      
      public static const LEGENDARY_MOD_RAPID_REGEX:* = /(Rapid|Rapidité|Veloz|Schnell|Rapido|Dynamiczny|Стремительное|迅速な|재빠른|速射)/i;
      
      private var _config:Object = null;
      
      private var _examineMenu:Object = null;
      
      private var _legendaryModsFromIni:Object = null;
      
      public var EnableRepairAll:Boolean = true;
      
      public var ShowDurability:Boolean = true;
      
      public var ImprovedQuantityMenu:Boolean = true;
      
      public var EnableQuickRepairButton:Boolean = true;
      
      public var DefaultCraftAmount:uint = 1;
      
      public var ShowInventoryItemCount:Boolean = true;
      
      public var ShowInventoryComponentsCount:Boolean = true;
      
      private var hasScannedLegendaryMods:* = false;
      
      private var legendaryModKeepList:* = [];
      
      private var legendaryModBlockList:* = [];
      
      private var timer:Timer;
      
      private var isUIinit:Boolean = false;
      
      private var inventoryCounts:* = {};
      
      private var ExamineMenuMode:String = "";
      
      private var PerksUIData:*;
      
      private var LegendaryPerksMenuData:*;
      
      private var perkCards_tf:TextField;
      
      private var perkCardsData:* = {};
      
      private var usedRepairKit:Boolean = false;
      
      private var CustomWorkbenchRepairHotkey:int = 0;
      
      private var CustomRepairKitRepairHotkey:int = 0;
      
      public var LastSelectedCategory:String = "";
      
      public var LastSelectedItem:String = "";
      
      public function ImprovedWorkbench(examineMenu:Object)
      {
         super();
         this._examineMenu = examineMenu;
         loadConfig();
         this.PerksUIData = BSUIDataManager.GetDataFromClient("PerksUIData").data;
         this.LegendaryPerksMenuData = BSUIDataManager.GetDataFromClient("LegendaryPerksMenuData").data;
         BSUIDataManager.Subscribe("PerksUIData",initPerkCardsConfig);
         BSUIDataManager.Subscribe("LegendaryPerksMenuData",initPerkCardsConfig);
         this._examineMenu.stage.addEventListener(KeyboardEvent.KEY_UP,this.keyUpHandler);
      }
      
      public static function ShowMessage(message:String) : void
      {
         GlobalFunc.ShowHUDMessage("[" + MOD_NAME + " v" + VERSION + "] " + message);
      }
      
      public static function toString(data:Object) : String
      {
         return new JSONEncoder(data).getString();
      }
      
      public static function getApiData(dataProvider:String) : Object
      {
         try
         {
            return BSUIDataManager.GetDataFromClient(dataProvider).data;
         }
         catch(e:Error)
         {
         }
         return {"message":"Error extracting data for " + dataProvider};
      }
      
      private static function parseNumber(obj:Object, defaultValue:Object = 0) : Number
      {
         if(obj != null)
         {
            var value:* = Number(obj);
            if(!isNaN(value))
            {
               return value;
            }
         }
         return defaultValue;
      }
      
      private static function indexOfCaseInsensitiveString(arr:Array, searchingIn:String, fromIndex:uint = 0) : int
      {
         var uppercaseSearchString:String = searchingIn.toUpperCase();
         var arrayLength:uint = arr.length;
         var index:uint = fromIndex;
         while(index < arrayLength)
         {
            var element:* = arr[index];
            if(element is String && uppercaseSearchString.indexOf(element.toUpperCase()) != -1)
            {
               return index;
            }
            index++;
         }
         return -1;
      }
      
      private static function countInString(str:String, char:String) : int
      {
         var count:int = 0;
         var i:int = str.length - 1;
         while(i >= 0)
         {
            if(str.charAt(i) == char)
            {
               count++;
            }
            i--;
         }
         return count;
      }
      
      private static function replaceInString(str:String, oldStr:String, newStr:String) : String
      {
         return str.split(oldStr).join(newStr);
      }
      
      private static function trimString(str:String) : String
      {
         var len:int = str.length;
         if(len == 0)
         {
            return str;
         }
         var first:int = 0;
         var last:int = len - 1;
         while(first < len && str.charAt(first) == " ")
         {
            first++;
         }
         if(first == last)
         {
            return str;
         }
         while(last >= 0 && str.charAt(last) == " ")
         {
            last--;
         }
         return str.substring(first,last + 1);
      }
      
      public function get Config() : *
      {
         return this._config;
      }
      
      public function keyUpHandler(event:Event) : void
      {
         if(event.keyCode == CustomRepairKitRepairHotkey)
         {
            if(_examineMenu.BGSCodeObj.OnRepairKit != null)
            {
               _examineMenu.BGSCodeObj.OnRepairKit();
               _examineMenu.displayError("RepairKitRepair hotkey");
            }
         }
         if(event.keyCode == CustomWorkbenchRepairHotkey)
         {
            this._examineMenu.BGSCodeObj.RepairSelectedItem();
            _examineMenu.displayError("WorkbenchRepair hotkey");
         }
      }
      
      private function loadConfig() : void
      {
         var loaderError:Function;
         var loaderComplete:Function;
         var url:URLRequest = null;
         var loader:URLLoader = null;
         try
         {
            loaderError = function(e:IOErrorEvent):void
            {
               Debug = true;
               _examineMenu.displayError("Error loading config: " + e.text);
            };
            loaderComplete = function(event:Event):void
            {
               var jsonData:Object;
               var line:uint;
               try
               {
                  jsonData = new JSONDecoder(loader.data,false).getValue();
                  _config = jsonData;
                  ShowDurability = Boolean(_config.showDurabilityValue);
                  EnableRepairAll = Boolean(_config.enableExamineRepairAll);
                  EnableQuickRepairButton = Boolean(_config.enableQuickRepairButton);
                  ImprovedQuantityMenu = Boolean(_config.enableImprovedQuantityMenu);
                  ShowInventoryItemCount = Boolean(_config.showInventoryItemCount);
                  ShowInventoryComponentsCount = Boolean(_config.showInventoryComponentsCount);
                  Debug = Boolean(_config.debug);
                  DEBUG_SELECTION = Boolean(_config.debugSelection);
                  if(_config.defaultCraftAmount && !isNaN(_config.defaultCraftAmount))
                  {
                     DefaultCraftAmount = GlobalFunc.Clamp(uint(_config.defaultCraftAmount),1,MAX_CRAFTABLE);
                  }
                  initPerkCardsConfig(null);
                  if(_config.customRepairKitRepairHotkey && !isNaN(_config.customRepairKitRepairHotkey))
                  {
                     CustomRepairKitRepairHotkey = int(_config.customRepairKitRepairHotkey);
                  }
                  if(_config.customWorkbenchRepairHotkey && !isNaN(_config.customWorkbenchRepairHotkey))
                  {
                     CustomWorkbenchRepairHotkey = int(_config.customWorkbenchRepairHotkey);
                  }
                  _examineMenu.displayError(MOD_NAME + " " + VERSION + " Config file loaded");
                  init();
                  _examineMenu.displayError("Initialized");
                  if(!_config.hideLoadMessage)
                  {
                     ShowMessage("Config file loaded!");
                  }
               }
               catch(e:JSONParseError)
               {
                  Debug = true;
                  line = e.text.substr(0,e.location).match(/\n/g).length + 1;
                  _examineMenu.displayError("Error parsing config: " + e.message + " in line " + line);
               }
               catch(e:Error)
               {
                  Debug = true;
                  _examineMenu.displayError("Error initializing config: " + e);
               }
            };
            url = new URLRequest(CONFIG_FILE_LOCATION);
            loader = new URLLoader();
            loader.load(url);
            loader.addEventListener(IOErrorEvent.IO_ERROR,loaderError);
            loader.addEventListener(Event.COMPLETE,loaderComplete);
         }
         catch(e:Error)
         {
            Debug = true;
            ShowMessage("Error loading config: " + e);
         }
      }
      
      private function init() : *
      {
         ItemCard_Entry.zel_ShowDurability = ShowDurability;
         QuantityMenu.zel_ImprovedMenu = ImprovedQuantityMenu;
         BSUIDataManager.Subscribe("ExamineMenuMode",function(event:FromClientDataEvent):*
         {
            ExamineMenuMode = event.data.mode;
            if(ExamineMenuMode == "crafting")
            {
               initLegendaryModTracking();
            }
            else if(ExamineMenuMode == "inspect")
            {
               if(!usedRepairKit && _config.autoUseRepairKit != null && Boolean(_config.autoUseRepairKit.enabled))
               {
                  usedRepairKit = true;
                  setTimeout(useRepairKit,100);
               }
            }
            if(perkCards_tf != null)
            {
               perkCards_tf.visible = ExamineMenuMode != "inspect";
            }
         });
         if(this.ShowInventoryItemCount)
         {
            BSUIDataManager.Subscribe("PlayerInventoryData",mapInventory);
         }
      }
      
      public function getCustomCraftQuantity() : uint
      {
         if(_config && _config.customCraftAmount && _config.customCraftAmount.enabled)
         {
            if(LastSelectedItem && LastSelectedCategory)
            {
               var customQuantity:uint = 1;
               for(configItemName in _config.customCraftAmount.itemNames)
               {
                  var regex:RegExp = new RegExp(configItemName,"i");
                  if(regex.test(LastSelectedItem))
                  {
                     customQuantity = uint(_config.customCraftAmount.itemNames[configItemName]);
                     if(_config.customCraftAmount.debug)
                     {
                        this._examineMenu.displayError("SET CustomCraftQuantity for itemName(" + configItemName + "): " + LastSelectedCategory + " > " + LastSelectedItem + " : " + customQuantity);
                     }
                     return customQuantity;
                  }
               }
               for(configCatName in _config.customCraftAmount.categoryNames)
               {
                  regex = new RegExp(configCatName,"i");
                  if(regex.test(LastSelectedCategory))
                  {
                     customQuantity = uint(_config.customCraftAmount.categoryNames[configCatName]);
                     if(_config.customCraftAmount.debug)
                     {
                        this._examineMenu.displayError("SET CustomCraftQuantity for categoryName(" + configCatName + "): " + LastSelectedCategory + " > " + LastSelectedItem + " : " + customQuantity);
                     }
                     return customQuantity;
                  }
               }
               if(_config.customCraftAmount.debug)
               {
                  this._examineMenu.displayError("CustomCraftQuantity NOT FOUND for: " + LastSelectedCategory + " > " + LastSelectedItem);
               }
            }
         }
         return DefaultCraftAmount;
      }
      
      private function useRepairKit() : void
      {
         if(false)
         {
            _examineMenu.displayError("entries: " + toString(_examineMenu.ItemCardList_mc.InfoObj));
         }
         if(_config.autoUseRepairKit.conditionUnder == null || isNaN(_config.autoUseRepairKit.conditionUnder))
         {
            _config.autoUseRepairKit.conditionUnder = 10;
         }
         if(_examineMenu.repairKitCount < 1)
         {
            _examineMenu.displayError("AutoUseRepairKit cancelled: no repair kits!");
            return;
         }
         var isWeaponOrArmor:Boolean = false;
         var isValid:Boolean = false;
         var i:int = _examineMenu.ItemCardList_mc.InfoObj.length - 1;
         while(i >= 0)
         {
            if(_examineMenu.ItemCardList_mc.InfoObj[i].text == "$health")
            {
               if(!(_examineMenu.ItemCardList_mc.InfoObj[i].currentHealth != -1 && _examineMenu.ItemCardList_mc.InfoObj[i].maximumHealth != 4294967295 && 100 * _examineMenu.ItemCardList_mc.InfoObj[i].currentHealth / _examineMenu.ItemCardList_mc.InfoObj[i].maximumHealth <= _config.autoUseRepairKit.conditionUnder))
               {
                  _examineMenu.displayError("AutoUseRepairKit cancelled: durability: " + _examineMenu.ItemCardList_mc.InfoObj[i].value + " > " + _config.autoUseRepairKit.conditionUnder);
                  break;
               }
               _examineMenu.displayError("AutoUseRepairKit: durability: " + _examineMenu.ItemCardList_mc.InfoObj[i].value + " <= " + _config.autoUseRepairKit.conditionUnder);
               if(_examineMenu.BGSCodeObj.OnRepairKit != null)
               {
                  isValid = true;
               }
            }
            else if(_examineMenu.ItemCardList_mc.InfoObj[i].text == "$dmg" || _examineMenu.ItemCardList_mc.InfoObj[i].text == "$dr")
            {
               isWeaponOrArmor = true;
            }
            i--;
         }
         if(isValid)
         {
            if(isWeaponOrArmor)
            {
               _examineMenu.BGSCodeObj.OnRepairKit();
               if(Boolean(_config.autoUseRepairKit.exitAfterRepair))
               {
                  setTimeout(_examineMenu.onBackButton,_config.autoUseRepairKit.exitDelay == null || isNaN(_config.autoUseRepairKit.exitDelay) ? 100 : _config.autoUseRepairKit.exitDelay);
               }
            }
            else
            {
               _examineMenu.displayError("AutoUseRepairKit cancelled: item is not weapon or armor!");
            }
         }
      }
      
      private function initPerkCardsTextField() : void
      {
         var cfg:* = _config.perkCardsConfig.textField || {};
         if(cfg.x == null || isNaN(cfg.x))
         {
            cfg.x = 0;
         }
         if(cfg.y == null || isNaN(cfg.y))
         {
            cfg.y = 400;
         }
         if(cfg.textSize == null || isNaN(cfg.textSize))
         {
            cfg.textSize = 20;
         }
         if(cfg.textFont == null)
         {
            cfg.textFont = "$MAIN_Font";
         }
         if(cfg.textAlign == null)
         {
            cfg.textAlign = "left";
         }
         cfg.textColor = cfg.textColor == null ? (cfg.textColor = 16777179) : int(cfg.textColor);
         this.perkCards_tf = new TextField();
         this.perkCards_tf.x = cfg.x;
         this.perkCards_tf.y = cfg.y;
         this.perkCards_tf.width = 500;
         this.perkCards_tf.height = 500;
         this.perkCards_tf.autoSize = TextFieldAutoSize.LEFT;
         this.perkCards_tf.multiline = true;
         this.perkCards_tf.selectable = false;
         this.perkCards_tf.mouseWheelEnabled = false;
         this.perkCards_tf.mouseEnabled = false;
         this.perkCards_tf.visible = false;
         var font:TextFormat = new TextFormat(cfg.textFont,cfg.textSize,cfg.textColor);
         font.align = cfg.textAlign;
         this.perkCards_tf.defaultTextFormat = font;
         this.perkCards_tf.setTextFormat(font);
         this.perkCards_tf.filters = Boolean(cfg.textShadow) ? [new DropShadowFilter(2,45,0,1,1,1,1,BitmapFilterQuality.HIGH)] : [];
         GlobalFunc.SetText(this.perkCards_tf,"",false);
         this._examineMenu.addChild(this.perkCards_tf);
      }
      
      private function initPerkCardsConfig(event:*) : void
      {
         if(_config == null || _config.perkCardsConfig == null || !_config.perkCardsConfig.enabled)
         {
            return;
         }
         if(PerksUIData == null || PerksUIData.perkCardDataA == null || PerksUIData.perkCardDataA.length == 0)
         {
            return;
         }
         if(LegendaryPerksMenuData == null || LegendaryPerksMenuData.perksArray == null || LegendaryPerksMenuData.perksArray.length == 0)
         {
            return;
         }
         if(_config.perkCardsConfig.perkCards == null || _config.perkCardsConfig.perkCards.length == 0)
         {
            this._examineMenu.displayError("PerkCardsConfig error: perkCards not found");
            return;
         }
         if(this.perkCards_tf != null)
         {
            return;
         }
         this.initPerkCardsTextField();
         var i:int = 0;
         while(i < PerksUIData.perkCardDataA.length)
         {
            if(_config.perkCardsConfig.perkCards.indexOf(PerksUIData.perkCardDataA[i].text) != -1)
            {
               if(PerksUIData.perkCardDataA[i].equipped)
               {
                  perkCardsData[PerksUIData.perkCardDataA[i].text] = PerksUIData.perkCardDataA[i].rank + 1;
               }
            }
            i++;
         }
         i = 0;
         while(i < PerksUIData.teammateCardDataA.length)
         {
            if(_config.perkCardsConfig.perkCards.indexOf(PerksUIData.teammateCardDataA[i].text) != -1)
            {
               if(PerksUIData.teammateCardDataA[i].equipped)
               {
                  if(perkCardsData[PerksUIData.teammateCardDataA[i].text] == null || perkCardsData[PerksUIData.teammateCardDataA[i].text] < PerksUIData.teammateCardDataA[i].rank + 1)
                  {
                     perkCardsData[PerksUIData.teammateCardDataA[i].text] = PerksUIData.teammateCardDataA[i].rank + 1;
                  }
               }
            }
            i++;
         }
         i = 0;
         while(i < LegendaryPerksMenuData.perksArray.length)
         {
            if(_config.perkCardsConfig.legendaryPerkCards.indexOf(LegendaryPerksMenuData.perksArray[i].perkName) != -1)
            {
               if(LegendaryPerksMenuData.perksArray[i].equipped)
               {
                  perkCardsData[LegendaryPerksMenuData.perksArray[i].perkName] = LegendaryPerksMenuData.perksArray[i].currentRank + 1;
               }
            }
            i++;
         }
         var formatEquipped:* = null;
         if(_config.perkCardsConfig.colorEquipped != null && !isNaN(_config.perkCardsConfig.colorEquipped))
         {
            formatEquipped = new TextFormat();
            formatEquipped.color = _config.perkCardsConfig.colorEquipped;
         }
         var formatUnequipped:* = null;
         if(_config.perkCardsConfig.colorUnequipped != null && !isNaN(_config.perkCardsConfig.colorUnequipped))
         {
            formatUnequipped = new TextFormat();
            formatUnequipped.color = _config.perkCardsConfig.colorUnequipped;
         }
         var applyFormats:* = [];
         var currentLineStartIndex:int = 0;
         this.perkCards_tf.text = _config.perkCardsConfig.headerText || "";
         if(this.perkCards_tf.text.length > 0)
         {
            this.perkCards_tf.text += "\n";
         }
         i = 0;
         while(i < _config.perkCardsConfig.perkCards.length)
         {
            currentLineStartIndex = this.perkCards_tf.text.length;
            if(perkCardsData[_config.perkCardsConfig.perkCards[i]] != null)
            {
               if(!_config.perkCardsConfig.showOnlyUnequipped)
               {
                  this.perkCards_tf.text += " " + _config.perkCardsConfig.formatEquipped.replace("{name}",_config.perkCardsConfig.perkCards[i]).replace("{rank}",perkCardsData[_config.perkCardsConfig.perkCards[i]]) + "\n";
                  if(formatEquipped != null)
                  {
                     applyFormats.push({
                        "format":formatEquipped,
                        "startIndex":currentLineStartIndex + 1,
                        "endIndex":this.perkCards_tf.text.length - 1
                     });
                  }
               }
            }
            else if(!_config.perkCardsConfig.showOnlyEquipped)
            {
               this.perkCards_tf.text += " " + _config.perkCardsConfig.formatUnequipped.replace("{name}",_config.perkCardsConfig.perkCards[i]).replace("{rank}","") + "\n";
               if(formatUnequipped != null)
               {
                  applyFormats.push({
                     "format":formatUnequipped,
                     "startIndex":currentLineStartIndex + 1,
                     "endIndex":this.perkCards_tf.text.length - 1
                  });
               }
            }
            i++;
         }
         i = 0;
         while(i < _config.perkCardsConfig.legendaryPerkCards.length)
         {
            currentLineStartIndex = this.perkCards_tf.text.length;
            if(perkCardsData[_config.perkCardsConfig.legendaryPerkCards[i]] != null)
            {
               if(!_config.perkCardsConfig.showOnlyUnequipped)
               {
                  this.perkCards_tf.text += " " + _config.perkCardsConfig.formatEquipped.replace("{name}",_config.perkCardsConfig.legendaryPerkCards[i]).replace("{rank}",perkCardsData[_config.perkCardsConfig.legendaryPerkCards[i]]) + "\n";
                  if(formatEquipped != null)
                  {
                     applyFormats.push({
                        "format":formatEquipped,
                        "startIndex":currentLineStartIndex + 1,
                        "endIndex":this.perkCards_tf.text.length - 1
                     });
                  }
               }
            }
            else if(!_config.perkCardsConfig.showOnlyEquipped)
            {
               this.perkCards_tf.text += " " + _config.perkCardsConfig.formatUnequipped.replace("{name}",_config.perkCardsConfig.legendaryPerkCards[i]).replace("{rank}","") + "\n";
               if(formatUnequipped != null)
               {
                  applyFormats.push({
                     "format":formatUnequipped,
                     "startIndex":currentLineStartIndex + 1,
                     "endIndex":this.perkCards_tf.text.length - 1
                  });
               }
            }
            i++;
         }
         i = 0;
         while(i < applyFormats.length)
         {
            this.perkCards_tf.setTextFormat(applyFormats[i].format,applyFormats[i].startIndex,applyFormats[i].endIndex);
            i++;
         }
         this.perkCards_tf.visible = ExamineMenuMode != "inspect";
         _examineMenu.displayError("Perk Cards Config initialized!");
      }
      
      public function initUI() : void
      {
         var i:int;
         var errorCode:String = "";
         try
         {
            if(isUIinit || !Config || !Config.uiConfig || !Config.uiConfig.enabled)
            {
               _examineMenu.alpha = 1;
               return;
            }
            isUIinit = true;
            errorCode = "hideVignette";
            if(Boolean(Config.uiConfig.hideVignette))
            {
               if(getQualifiedClassName(_examineMenu.getChildAt(1)) == "flash.display::MovieClip")
               {
                  _examineMenu.getChildAt(1).visible = false;
               }
            }
            errorCode = "hideBackground";
            if(Boolean(Config.uiConfig.hideBackground))
            {
               _examineMenu.CenterShadedBG_mc.visible = false;
               _examineMenu.ItemCardContainer_mc.Background_mc.visible = false;
            }
            errorCode = "hideHeader";
            if(Boolean(Config.uiConfig.hideHeader))
            {
               _examineMenu.Header_mc.visible = false;
            }
            errorCode = "ItemName";
            if(Config.uiConfig.ItemName)
            {
               applyUIChanges(_examineMenu.ItemName_tf,Config.uiConfig.ItemName);
            }
            errorCode = "ItemDescription";
            if(Config.uiConfig.ItemDescription)
            {
               applyUIChanges(_examineMenu.LegendaryItemDescription_tf,Config.uiConfig.ItemDescription);
            }
            errorCode = "ItemCard";
            if(Config.uiConfig.ItemCard)
            {
               applyUIChanges(_examineMenu.ItemCardContainer_mc,Config.uiConfig.ItemCard);
            }
            errorCode = "Inventory";
            if(Config.uiConfig.Inventory)
            {
               applyUIChanges(_examineMenu.InventoryBase_mc,Config.uiConfig.Inventory);
            }
            errorCode = "CraftingHierarchy";
            if(Config.uiConfig.CraftingHierarchy)
            {
               applyUIChanges(_examineMenu.CraftingHeirarchy_mc,Config.uiConfig.CraftingHierarchy);
            }
            errorCode = "KnownMods";
            if(Config.uiConfig.KnownMods)
            {
               applyUIChanges(_examineMenu.KnownModsInfo_mc,Config.uiConfig.KnownMods);
            }
            errorCode = "ModDescription";
            if(Config.uiConfig.ModDescription)
            {
               applyUIChanges(_examineMenu.ModDescriptionBase_mc,Config.uiConfig.ModDescription);
            }
            errorCode = "Mods";
            if(Config.uiConfig.Mods)
            {
               applyUIChanges(_examineMenu.CurrentModsBase_mc,Config.uiConfig.Mods);
               applyUIChanges(_examineMenu.ModSlotBase_mc,Config.uiConfig.Mods);
            }
            errorCode = "PerksLabel";
            if(Config.uiConfig.PerksLabel)
            {
               applyUIChanges(_examineMenu.perkPanelLabel_mc,Config.uiConfig.PerksLabel);
            }
            errorCode = "PerksPanel1";
            if(Config.uiConfig.PerksPanel1)
            {
               applyUIChanges(_examineMenu.PerkPanel0_mc,Config.uiConfig.PerksPanel1);
            }
            errorCode = "PerksPanel2";
            if(Config.uiConfig.PerksPanel2)
            {
               applyUIChanges(_examineMenu.PerkPanel1_mc,Config.uiConfig.PerksPanel2);
            }
            _examineMenu.alpha = 1;
            _examineMenu.displayError("UI Config initialized!");
            if(Config.debugChildren)
            {
               i = 0;
               while(i < _examineMenu.numChildren)
               {
                  _examineMenu.displayError(i + ":" + getQualifiedClassName(_examineMenu.getChildAt(i)));
                  if(i == Config.uiConfig.testId)
                  {
                     if(_examineMenu.getChildAt(i).visible != null && _examineMenu.getChildAt(i).visible != undefined)
                     {
                        _examineMenu.getChildAt(i).visible = false;
                        _examineMenu.displayError("alpha set");
                     }
                     else
                     {
                        _examineMenu.displayError("alpha not set");
                     }
                  }
                  i++;
               }
            }
         }
         catch(e:*)
         {
            Debug = true;
            _examineMenu.displayError("initUI error (" + errorCode + "): " + e);
         }
      }
      
      public function mapInventory(event:*) : void
      {
         if(event == null || event.data == null || event.data.InventoryList == null || event.data.InventoryList.length == 0)
         {
            _examineMenu.displayError("mapInventory: InventoryList not found!");
            return;
         }
         inventoryCounts = {};
         var i:int = 0;
         while(i < event.data.InventoryList.length)
         {
            var item:* = event.data.InventoryList[i];
            var parts:* = item.text.split("x");
            if(/.+x[0-9]+/.test(item.text))
            {
               var itemText:String = item.text.replace(/\s*x[0-9]+/,"");
            }
            else if(item.text.indexOf("¢") != -1)
            {
               itemText = item.text.replace(/\s*¢/,"");
            }
            else
            {
               itemText = item.text;
            }
            if(inventoryCounts[itemText] > 0)
            {
               inventoryCounts[itemText] += item.count;
            }
            else
            {
               inventoryCounts[itemText] = item.count;
            }
            i++;
         }
         _examineMenu.displayError("Inventory count mapped!");
         updateInventoryCount();
      }
      
      public function updateInventoryCount() : void
      {
         var i:int;
         var count:*;
         try
         {
            if(this.ShowInventoryItemCount && ExamineMenuMode == "crafting")
            {
               i = 0;
               while(i < _examineMenu.InventoryBase_mc.InventoryList_mc.entryList.length)
               {
                  count = inventoryCounts[_examineMenu.InventoryBase_mc.InventoryList_mc.entryList[i].text.replace(/\s*x[0-9]+/,"").replace(/\s*¢/,"")];
                  if(count > 0)
                  {
                     _examineMenu.InventoryBase_mc.InventoryList_mc.entryList[i].text += " (" + count + ")";
                  }
                  i++;
               }
               _examineMenu.InventoryBase_mc.InventoryList_mc.InvalidateData();
            }
         }
         catch(e:*)
         {
            Debug = true;
            _examineMenu.displayError("Error updating inventory count: " + e);
         }
         this.updateComponentsCount();
      }
      
      public function updateComponentsCount() : void
      {
         var i:int;
         var count:*;
         try
         {
            if(this.ShowInventoryComponentsCount)
            {
               i = 0;
               while(i < _examineMenu.ModSlotBase_mc.ModSlotList_mc.entryList.length)
               {
                  count = inventoryCounts[_examineMenu.ModSlotBase_mc.ModSlotList_mc.entryList[i].text.replace(/\s*[0-9]+\/[0-9]+/,"").replace(/\s*¢/,"")];
                  if(count > 0)
                  {
                     _examineMenu.ModSlotBase_mc.ModSlotList_mc.entryList[i].text += " (" + count + ")";
                  }
                  i++;
               }
               _examineMenu.ModSlotBase_mc.ModSlotList_mc.InvalidateData();
            }
         }
         catch(e:*)
         {
            Debug = true;
            _examineMenu.displayError("Error updating components count: " + e);
         }
      }
      
      private function setAlignment(obj:*, align:String) : void
      {
         if(obj != null && (align == "left" || align == "right" || align == "center"))
         {
            var textFormat:* = obj.getTextFormat();
            if(textFormat != null)
            {
               textFormat.align = align;
               obj.defaultTextFormat = textFormat;
               obj.setTextFormat(textFormat);
            }
         }
      }
      
      private function applyUIChanges(obj:*, cfg:Object) : void
      {
         if(obj != null)
         {
            obj.x += parseNumber(cfg.x);
            obj.y += parseNumber(cfg.y);
            if(obj is TextField)
            {
               obj.width += parseNumber(cfg.width);
               setAlignment(obj,cfg.align);
            }
            obj.alpha = 1;
         }
      }
      
      private function onSubUpdated(event:Event) : *
      {
         var data:String = toString(event);
         this._examineMenu.displayError("Event listener data for: " + Config.testMethod);
         this._examineMenu.displayError(data);
      }
      
      public function ProcessUserEvent(strEventName:String, isKeyDown:Boolean) : Boolean
      {
         if(!Debug)
         {
            return false;
         }
         if(Config.debugKeys)
         {
            this._examineMenu.displayError("Event: " + strEventName + " (" + isKeyDown + ")");
         }
         if(strEventName == "Up")
         {
            if(Config.testMethod != null)
            {
               var apiData:* = getApiData(Config.testMethod);
               var data:String = toString(apiData);
               this._examineMenu.displayError("Retrieve data for: " + Config.testMethod);
               this._examineMenu.displayError(data);
            }
         }
         else if(strEventName == "Down")
         {
            var _i:* = 0;
         }
         else if(strEventName == "Left")
         {
            this._examineMenu.displayError("CLS",true);
         }
         else if(strEventName == "Right")
         {
            if(Config.childrenOf)
            {
               if(this._examineMenu[Config.childrenOf] == null)
               {
                  this._examineMenu.displayError(Config.childrenOf + " not found in examinemenu");
               }
               else
               {
                  this._examineMenu.displayError("Children of: " + Config.childrenOf);
                  for(var i in this._examineMenu[Config.childrenOf])
                  {
                     this._examineMenu.displayError(i + " : " + this._examineMenu[Config.childrenOf][i] + " : " + getQualifiedClassName(this._examineMenu[Config.childrenOf][i]));
                  }
               }
            }
            if(Config.exec)
            {
               this._examineMenu.displayError("exec");
               i = 0;
               while(i < Config.exec.length)
               {
                  this._examineMenu.displayError("exec0: " + Config.exec[i] + ", " + Config.exec[i].length);
                  this._examineMenu.displayError(Config.exec[i] + " in: " + this._examineMenu);
                  this._examineMenu.displayError(Config.exec[i] in this._examineMenu);
                  if("length" in Config.exec[i])
                  {
                     var j:int = 0;
                     this._examineMenu.displayError("exec1: " + Config.exec[i][j]);
                     while(j < Config.exec[i].length)
                     {
                        this._examineMenu.displayError(Config.exec[i][j] + ": " + toString(this._examineMenu.getChildByName(Config.exec[i]).getChildByName(Config.exec[i][j])));
                        j++;
                     }
                  }
                  else
                  {
                     this._examineMenu.displayError(Config.exec[i] + ": " + toString(this._examineMenu.getChildByName(Config.exec[i])));
                  }
                  i++;
               }
            }
            this._examineMenu.displayError("exec not found");
         }
         return false;
      }
      
      private function initLegendaryModTracking() : *
      {
         if(_config == null || _config.legendaryModTrackingConfig == null || !_config.legendaryModTrackingConfig.enabled)
         {
            return;
         }
         if(_config.legendaryModTrackingConfig.keepList != null)
         {
            this.legendaryModKeepList = _config.legendaryModTrackingConfig.keepList.map(function(mod:*):*
            {
               return mod.toLowerCase();
            });
            this._examineMenu.displayError("Legendary Mods to Keep: " + this.legendaryModKeepList.join(", "));
         }
         if(_config.legendaryModTrackingConfig.blockList != null)
         {
            this.legendaryModBlockList = _config.legendaryModTrackingConfig.blockList.map(function(mod:*):*
            {
               return mod.toLowerCase();
            });
            this._examineMenu.displayError("Legendary Mods to Block: " + this.legendaryModBlockList.join(", "));
         }
         setTimeout(loadExistingItemsmodIni,25);
         setTimeout(writeLegendaryModsToFile,350);
      }
      
      private function writeLegendaryModsToFile() : *
      {
         if(ExamineMenuMode != "crafting")
         {
            this._examineMenu.displayError("Examine menu mode not crafting (" + ExamineMenuMode + "), saving Legendary mods cancelled!");
            return;
         }
         if(this.hasScannedLegendaryMods)
         {
            return;
         }
         if(!this.isSfeDefined() && !Config.SFEENABLED)
         {
            this._examineMenu.displayError("Cannot find SFE, saving Legendary mods cancelled!");
            ShowMessage("Cannot find SFE, saving Legendary mods cancelled!");
            return;
         }
         var accountInfoData:* = BSUIDataManager.GetDataFromClient("AccountInfoData").data;
         if(accountInfoData.worldType == 7 || accountInfoData.worldType == 6 || accountInfoData.worldType == 5 && accountInfoData.athenaName != null && accountInfoData.athenaName.length > 0)
         {
            this._examineMenu.displayError("Custom world, saving Legendary mods cancelled!");
            ShowMessage("Custom world, saving Legendary mods cancelled!");
            return;
         }
         var characterName:* = BSUIDataManager.GetDataFromClient("CharacterNameData").data.characterName;
         if(!characterName)
         {
            this._examineMenu.displayError("Error fetching character name, saving Legendary mods cancelled!");
            ShowMessage("Error fetching character name, saving Legendary mods cancelled!");
            return;
         }
         this.hasScannedLegendaryMods = true;
         var legendaryModsList1:* = this.getAvailableLegendaryMods();
         this._examineMenu.onFilterAtx();
         var legendaryModsList2:* = this.getAvailableLegendaryMods(true);
         this._examineMenu.onFilterAtx();
         if(Config.debugList)
         {
            this._examineMenu.displayError("1st list: " + legendaryModsList1.length);
            var out:String = "";
            for each(l in legendaryModsList1)
            {
               out += l.fullName + ", ";
            }
            this._examineMenu.displayError(out);
            out = "";
            for each(l in legendaryModsList2)
            {
               out += l.fullName + ", ";
            }
            this._examineMenu.displayError("2nd list: " + legendaryModsList2.length);
            this._examineMenu.displayError(out);
         }
         if(legendaryModsList1.length >= legendaryModsList2.length)
         {
            var allLegendaryMods:Array = legendaryModsList1;
            var learnedLegendaryMods:Array = legendaryModsList2;
         }
         else
         {
            allLegendaryMods = legendaryModsList2;
            learnedLegendaryMods = legendaryModsList1;
         }
         if(allLegendaryMods.length == 0)
         {
            this._examineMenu.displayError("No legendary mods data found!");
            return;
         }
         var learnedLegendaryModNamesDict:* = {};
         var i:* = 0;
         while(i < learnedLegendaryMods.length)
         {
            var currentMod:Object = learnedLegendaryMods[i];
            learnedLegendaryModNamesDict[currentMod.fullName] = true;
            i++;
         }
         var j:* = 0;
         while(j < allLegendaryMods.length)
         {
            currentMod = allLegendaryMods[j];
            currentMod.isLearned = Boolean(learnedLegendaryModNamesDict[currentMod.fullName]);
            var currentModName:* = trimString(replaceInString(currentMod.fullName.toLowerCase(),"¬",""));
            currentMod.isKept = this.legendaryModKeepList.indexOf(currentMod.fullName) != -1 || this.legendaryModKeepList.indexOf(currentModName) != -1;
            j++;
         }
         if(_legendaryModsFromIni != null)
         {
            _legendaryModsFromIni.version = VERSION;
            if(!_legendaryModsFromIni.characterInventories)
            {
               var prevLegendaryMods:* = null;
               _legendaryModsFromIni.characterInventories = {};
            }
            else if(_legendaryModsFromIni.characterInventories[characterName] != null)
            {
               prevLegendaryMods = _legendaryModsFromIni.characterInventories[characterName].legendaryMods;
            }
            else
            {
               prevLegendaryMods = null;
            }
            _legendaryModsFromIni.characterInventories[characterName] = {"legendaryMods":allLegendaryMods};
            this.writeData(new JSONEncoder(_legendaryModsFromIni).getString());
            if(prevLegendaryMods != null && _config.legendaryModTrackingConfig.displayChanges)
            {
               this.compareLearnedLegendaryMods(prevLegendaryMods,allLegendaryMods,characterName);
            }
         }
         else
         {
            var data:* = {
               "version":VERSION,
               "modName":MOD_NAME
            };
            data.characterInventories = {};
            data.characterInventories[characterName] = {"legendaryMods":allLegendaryMods};
            this.writeData(new JSONEncoder(data).getString());
         }
      }
      
      private function getAvailableLegendaryMods(doNotSkip:Boolean = false) : Object
      {
         var legendaryModIndexes:Array = [];
         var i:* = 0;
         while(i < this._examineMenu.ModSlotListObject.entryList.length)
         {
            var slotName:* = this._examineMenu.ModSlotListObject.entryList[i].slotName;
            if(indexOfCaseInsensitiveString(LEGENDARY_MOD_LOCALIZED,slotName) != -1)
            {
               legendaryModIndexes.push(i);
            }
            i++;
         }
         if(legendaryModIndexes.length == 0)
         {
            return [];
         }
         var modSlotStartingIndex:* = this._examineMenu.ModSlotListObject.selectedIndex || 0;
         var modListStartingIndex:* = this._examineMenu.ModListObject.selectedIndex || 0;
         var learnedModsList:* = [];
         var craftLegendaryModsIndex:* = 0;
         while(craftLegendaryModsIndex < legendaryModIndexes.length)
         {
            this._examineMenu.ModSlotListObject.selectedIndex = legendaryModIndexes[craftLegendaryModsIndex];
            this._examineMenu.ModSlotListObject.selectedEntry;
            if(legendaryModIndexes[craftLegendaryModsIndex] == this._examineMenu.ModSlotListObject.selectedIndex)
            {
               var j:* = 0;
               while(j < this._examineMenu.ModListObject.entryList.length)
               {
                  this._examineMenu.ModListObject.selectedIndex = j;
                  var legendaryMod:* = doNotSkip ? this._examineMenu.ModListObject.entryList[j] : this._examineMenu.ModListObject.selectedEntry;
                  if(j == this._examineMenu.ModListObject.selectedIndex || doNotSkip)
                  {
                     var legendaryModFullName:* = legendaryMod.text;
                     var legendaryModStars:* = countInString(legendaryModFullName,"¬");
                     var legendaryModName:* = trimString(replaceInString(legendaryModFullName,"¬",""));
                     var legendaryModDesc:* = {};
                     var descParts:* = legendaryMod.description.split("\n");
                     var k:* = 0;
                     var isBlocked:* = this.legendaryModBlockList.indexOf(legendaryModName.toLowerCase()) != -1;
                     while(!isBlocked && k < descParts.length)
                     {
                        var part:* = descParts[k].replace(LEGENDARY_MOD_CURRENTLY_REGEX,"").replace(/^\s+|\s+$/g,"");
                        if(part.length != 0)
                        {
                           var endOfBracketIndex:* = part.indexOf("] ");
                           if(endOfBracketIndex > -1)
                           {
                              var findPowerArmorIndex:int = int(part.search(LEGENDARY_MOD_POWER_ARMOR_REGEX));
                              var findArmorIndex:int = int(part.search(LEGENDARY_MOD_ARMOR_REGEX));
                              var findWeaponsIndex:int = int(part.search(LEGENDARY_MOD_WEAPONS_REGEX));
                              if(findPowerArmorIndex > -1 && findPowerArmorIndex < endOfBracketIndex)
                              {
                                 legendaryModDesc.powerArmor = part.slice(endOfBracketIndex + 2);
                              }
                              else if(findArmorIndex > -1 && findArmorIndex < endOfBracketIndex)
                              {
                                 legendaryModDesc.armor = part.slice(endOfBracketIndex + 2);
                              }
                              else if(findWeaponsIndex > -1 && findWeaponsIndex < endOfBracketIndex)
                              {
                                 legendaryModDesc.weapons = part.slice(endOfBracketIndex + 2);
                              }
                              else
                              {
                                 legendaryModDesc["unknown_" + k] = part.slice(endOfBracketIndex + 2);
                              }
                           }
                           else if(legendaryModName.search(LEGENDARY_MOD_RAPID_REGEX) > -1)
                           {
                              legendaryModDesc.ranged = part;
                              legendaryModDesc.melee = part.replace("25%","40%");
                           }
                           else if(!legendaryModDesc.all)
                           {
                              legendaryModDesc.all = part;
                           }
                           else
                           {
                              legendaryModDesc["unknown_" + k] = part;
                           }
                        }
                        k++;
                     }
                     if(!isBlocked)
                     {
                        learnedModsList.push({
                           "fullName":legendaryModFullName,
                           "stars":legendaryModStars,
                           "name":legendaryModName,
                           "description":legendaryModDesc
                        });
                     }
                  }
                  j++;
               }
            }
            craftLegendaryModsIndex++;
         }
         this._examineMenu.ModSlotListObject.selectedIndex = modSlotStartingIndex;
         this._examineMenu.ModListObject.selectedIndex = modListStartingIndex;
         return learnedModsList;
      }
      
      private function compareLearnedLegendaryMods(oldMods:Array, newMods:Array, characterName:String) : void
      {
         var modPair:*;
         var currentMod:Object;
         var hasChanges:Boolean;
         var prevDebug:Boolean;
         var delayDisableLog:uint;
         var oldModsDict:* = {};
         var newModsDict:* = {};
         var addedMods:Array = [];
         var removedMods:Array = [];
         var learnedMods:Array = [];
         var unlearnedMods:Array = [];
         var invalidMods:Array = [];
         var knownModsCount:Array = [[0,0],[0,0],[0,0],[0,0]];
         var i:int = 0;
         try
         {
            while(i < oldMods.length)
            {
               currentMod = oldMods[i];
               oldModsDict[currentMod.fullName] = currentMod;
               i++;
            }
            i = 0;
            while(i < newMods.length)
            {
               currentMod = newMods[i];
               newModsDict[currentMod.fullName] = currentMod;
               if(oldModsDict[currentMod.fullName] == null)
               {
                  addedMods.push(currentMod.fullName);
               }
               else if(oldModsDict[currentMod.fullName].isLearned != currentMod.isLearned)
               {
                  if(currentMod.isLearned)
                  {
                     learnedMods.push(currentMod.fullName);
                  }
                  else
                  {
                     unlearnedMods.push(currentMod.fullName);
                  }
               }
               if(currentMod.stars > 0 && currentMod.stars <= knownModsCount.length)
               {
                  knownModsCount[currentMod.stars - 1][0] += int(currentMod.isLearned);
               }
               else
               {
                  invalidMods.push(currentMod.fullName);
               }
               knownModsCount[currentMod.stars - 1][1]++;
               i++;
            }
            i = 0;
            while(i < oldMods.length)
            {
               currentMod = oldMods[i];
               if(newModsDict[currentMod.fullName] == null)
               {
                  removedMods.push(currentMod.fullName);
               }
               i++;
            }
            prevDebug = Debug;
            Debug = true;
            this._examineMenu.displayError("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
            this._examineMenu.displayError("Legendary mod tracking log for: " + characterName);
            this._examineMenu.displayError("Total mods known:");
            i = 0;
            while(i < knownModsCount.length)
            {
               modPair = knownModsCount[i];
               this._examineMenu.displayError("¬¬¬¬¬".substr(0,i + 1) + " " + modPair[0] + "/" + modPair[1] + " (" + (100 * modPair[0] / (modPair[1] > 0 ? modPair[1] : 1)).toFixed(0) + "%)");
               i++;
            }
            hasChanges = false;
            if(addedMods.length)
            {
               hasChanges = true;
               this._examineMenu.displayError("Mods added (" + addedMods.length + "): " + addedMods.join(", "));
            }
            if(learnedMods.length)
            {
               hasChanges = true;
               this._examineMenu.displayError("Mods learned (" + learnedMods.length + "): " + learnedMods.join(", "));
            }
            if(removedMods.length)
            {
               hasChanges = true;
               this._examineMenu.displayError("MODS REMOVED (" + removedMods.length + "): " + removedMods.join(", "));
            }
            if(unlearnedMods.length)
            {
               hasChanges = true;
               this._examineMenu.displayError("MODS UNLEARNED (" + unlearnedMods.length + "): " + unlearnedMods.join(", "));
               this._examineMenu.displayError("UNLEARNED MODS ARE MOST LIKELY GAME BUG - CONSIDER REPORTING IT TO DEVS!");
               setTimeout(this._examineMenu.displayError,14000," ");
            }
            if(invalidMods.length)
            {
               hasChanges = true;
               this._examineMenu.displayError("Mods with invalid number of stars (" + invalidMods.length + "): " + invalidMods.join(", "));
            }
            if(hasChanges)
            {
               delayDisableLog = uint(unlearnedMods.length ? 14100 : 7100);
               setTimeout(this._examineMenu.displayError,7000," ");
            }
            else
            {
               this._examineMenu.displayError("No mod changes");
               delayDisableLog = 100;
            }
            this._examineMenu.displayError("~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~");
            if(Debug != prevDebug)
            {
               setTimeout(function():void
               {
                  Debug = prevDebug;
               },delayDisableLog);
            }
         }
         catch(e:*)
         {
            Debug = true;
            this._examineMenu.displayError("Error in compareLearnedLegendaryMods: " + e);
         }
      }
      
      public function isSfeDefined() : Boolean
      {
         return this._examineMenu.__SFCodeObj != null && this._examineMenu.__SFCodeObj.call != null;
      }
      
      protected function writeData(data:String) : void
      {
         try
         {
            if(this.isSfeDefined())
            {
               this._examineMenu.__SFCodeObj.call("writeLegendaryModsFile",data);
               this._examineMenu.displayError("Done saving Legendary mods!");
            }
            else
            {
               this._examineMenu.displayError("Cannot find SFE, writing to file cancelled!");
            }
         }
         catch(e:Error)
         {
            Debug = true;
            this._examineMenu.displayError("Error saving Legendary mods! " + e);
         }
      }
      
      private function loadExistingItemsmodIni() : void
      {
         var loaderComplete:Function;
         var url:URLRequest;
         var loader:URLLoader;
         if(ExamineMenuMode != "crafting")
         {
            _examineMenu.displayError("loadExistingItemsmodIni cancelled!");
            return;
         }
         if(_legendaryModsFromIni != null)
         {
            return;
         }
         url = null;
         loader = null;
         try
         {
            loaderComplete = function(event:Event):void
            {
               var data:Object;
               var decoder:JsonDecoderAsync;
               var regex:RegExp;
               try
               {
                  if(loader.data.search(/\"modName\":\s*\"ImprovedWorkbench\"/) != -1)
                  {
                     decoder = new JsonDecoderAsync(loader.data,false);
                     if(!decoder.process())
                     {
                        _examineMenu.displayError("JSONDecoderAsync error: " + decoder.result);
                     }
                     else
                     {
                        _legendaryModsFromIni = decoder.result;
                     }
                  }
                  else
                  {
                     _examineMenu.displayError("Existing LegendaryMods not loaded, invalid extractor mod name");
                  }
               }
               catch(e:Error)
               {
                  Debug = true;
                  _examineMenu.displayError("Error parsing existing LegendaryMods file " + e);
               }
               if(_legendaryModsFromIni)
               {
                  _examineMenu.displayError("Legendary mods data loaded! " + LEGENDARY_LOAD_FILE_LOCATION);
               }
               else
               {
                  _examineMenu.displayError("Legendary mods data not loaded!");
               }
            };
            url = new URLRequest(LEGENDARY_LOAD_FILE_LOCATION);
            loader = new URLLoader();
            loader.addEventListener(Event.COMPLETE,loaderComplete);
            loader.load(url);
         }
         catch(e:Error)
         {
            Debug = true;
            _examineMenu.displayError("Error loading existing LegendaryMods file: " + e.getStackTrace());
         }
      }
   }
}

