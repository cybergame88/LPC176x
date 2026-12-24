/*
  Post processor Fusion 360 cho may tu dung: SKR 1.4 Turbo + grblHAL (LPC176x).

  Dung cho 3 loai firmware trong thu muc firmware/ : 5 truc A-B, 5 truc A-C (co RTCP) va 3 truc.
  Huong dan: post/HUONG_DAN.md

  Trong Setup cua Fusion, voi CA HAI kieu 5 truc: Z huong len khoi mat ban (mat ban nam ngang),
  X trung voi truc X cua may. Post xuat toa do mui dao tren phoi, firmware tu bu tam xoay (M851).

  Kieu A-B: firmware lay tu the A0 (mat ban dung) lam chuan, nen post doi truc:
    X = x, Y = z, Z = -y, A = goc nghieng + 90, B = goc ban xoay.
  Kieu A-C: X, Y, Z giu nguyen, A = goc nghieng, C = goc ban xoay.
*/

description = "SKR 1.4 grblHAL 5 truc (A-B / A-C, RTCP)";
vendor = "grblHAL";
vendorUrl = "https://github.com/cybergame88/LPC176x";
longDescription = "Post cho may tu dung chay grblHAL tren SKR 1.4 Turbo: 5 truc hai ban xoay A-B hoac A-C co RTCP (M851), hoac 3 truc.";

extension = "nc";
setCodePage("ascii");

capabilities = CAPABILITY_MILLING;
minimumRevision = 45899;
tolerance = spatial(0.002, MM);
minimumChordLength = spatial(0.25, MM);
minimumCircularRadius = spatial(0.01, MM);
maximumCircularRadius = spatial(1000, MM);
minimumCircularSweep = toRad(0.01);
maximumCircularSweep = toRad(180);
allowHelicalMoves = true;
allowedCircularPlanes = undefined;
highFeedrate = (unit == IN) ? 100 : 2500;

properties = {
  machineType: {
    title      : "1. Kieu may",
    description: "Phai dung voi firmware dang nap trong board.",
    group      : "configuration",
    type       : "enum",
    values     : [
      {title:"5 truc A-B (RTCP)", id:"AB"},
      {title:"5 truc A-C (RTCP)", id:"AC"},
      {title:"3 truc", id:"3X"}
    ],
    value      : "AB",
    scope      : "post"
  },
  tiltMin: {
    title      : "2. Goc nghieng nho nhat (do)",
    description: "Tinh tu luc mat ban nam ngang = 0. Kieu A-B: lay goc A tren may tru 90. Kieu A-C: bang goc A tren may.",
    group      : "configuration",
    type       : "number",
    value      : -90,
    scope      : "post"
  },
  tiltMax: {
    title      : "3. Goc nghieng lon nhat (do)",
    description: "Tinh tu luc mat ban nam ngang = 0. Kieu A-B: lay goc A tren may tru 90. Kieu A-C: bang goc A tren may.",
    group      : "configuration",
    type       : "number",
    value      : 30,
    scope      : "post"
  },
  toolLengths: {
    title      : "4. Chieu dai dao so voi dao chuan (mm)",
    description: "So dao = chenh lech chieu dai, cach nhau bang dau cham phay. Vi du: 1=0; 2=12.5; 3=-4.2",
    group      : "configuration",
    type       : "string",
    value      : "1=0",
    scope      : "post"
  },
  retractZ: {
    title      : "5. Z rut dao an toan (MPos, mm)",
    description: "Toa do may (G53) khi thay dao va khi xoay ban. Phai cao hon moi thu tren ban o moi goc xoay, va thap hon cong tac hanh trinh.",
    group      : "configuration",
    type       : "number",
    value      : -5,
    scope      : "post"
  },
  approach: {
    title      : "6. Khoang tiep can (mm)",
    description: "Khi ban xoay, dao toi diem cach vi tri bat dau mot khoang nay theo truc dao, roi moi di thang vao.",
    group      : "configuration",
    type       : "number",
    value      : 10,
    scope      : "post"
  },
  parkXY: {
    title      : "7. Dua X, Y ra cho trong truoc khi xoay ban",
    description: "Bat neu phoi cao co the cham dao khi ban xoay. Dung hai gia tri MPos ben duoi.",
    group      : "configuration",
    type       : "boolean",
    value      : false,
    scope      : "post"
  },
  parkX: {
    title      : "8. X cho trong (MPos, mm)",
    description: "Toa do may.",
    group      : "configuration",
    type       : "number",
    value      : -5,
    scope      : "post"
  },
  parkY: {
    title      : "9. Y cho trong (MPos, mm)",
    description: "Toa do may.",
    group      : "configuration",
    type       : "number",
    value      : -5,
    scope      : "post"
  },
  spindleDelay: {
    title      : "Cho spindle dat toc do (giay)",
    description: "Thoi gian dung sau M3.",
    group      : "preferences",
    type       : "number",
    value      : 3,
    scope      : "post"
  },
  homeRotary: {
    title      : "Dua ban ve nam ngang khi xong",
    description: "Cuoi chuong trinh dua goc nghieng va ban xoay ve 0.",
    group      : "preferences",
    type       : "boolean",
    value      : true,
    scope      : "post"
  }
};

var gFormat = createFormat({prefix:"G", decimals:1});
var mFormat = createFormat({prefix:"M", decimals:0});
var xyzFormat = createFormat({decimals:(unit == MM ? 3 : 4), forceDecimal:true});
var degFormat = createFormat({decimals:3, forceDecimal:true}); // values in degrees
var feedFormat = createFormat({decimals:(unit == MM ? 1 : 2)});
var rpmFormat = createFormat({decimals:0});
var secFormat = createFormat({decimals:2});

var xOutput = createVariable({prefix:"X"}, xyzFormat);
var yOutput = createVariable({prefix:"Y"}, xyzFormat);
var zOutput = createVariable({prefix:"Z"}, xyzFormat);
var tiltOutput = createVariable({prefix:"A"}, degFormat);
var tableOutput; // B or C
var feedOutput = createVariable({prefix:"F"}, feedFormat);
var gMotionModal = createModal({}, gFormat);
var gPlaneModal = createModal({}, gFormat);

var is5X = false;
var isAB = false;
var toolLength = {};      // tool number -> length offset, mm
var rtcpOn = false;
var currentABC = undefined;
var currentWCS = undefined;
var currentSpeed = undefined;
var currentCoolant = undefined;
var lastTable = undefined; // to detect large jumps, radians

function writeBlock() {
  writeWords(arguments);
}

function toAscii(text) {
  var s = String(text);
  if (s.normalize) {
    s = s.normalize("NFD");
  }
  return s.replace(/\u0111/g, "d").replace(/\u0110/g, "D").replace(/[^ A-Za-z0-9.,=_+\-:\/]/g, "");
}

function writeComment(text) {
  writeln("(" + toAscii(text) + ")");
}

function mm(value) {
  return toPreciseUnit(value, MM);
}

function parseToolLengths() {
  var items = String(getProperty("toolLengths")).split(";");
  for (var i = 0; i < items.length; ++i) {
    var item = items[i].replace(/\s/g, "");
    if (item == "") {
      continue;
    }
    var m = /^T?(\d+)=([+\-]?\d+(\.\d+)?)$/i.exec(item);
    if (!m) {
      error("Chieu dai dao khong hop le: '" + item + "'. Viet dang 1=0; 2=12.5 (dau thap phan la dau cham).");
      return;
    }
    toolLength[m[1]] = parseFloat(m[2]);
  }
}

// ---- Coordinates -------------------------------------------------------------------------------

/** Setup frame (table level, Z up) to the frame the firmware uses when RTCP is on. */
function toFirmware(x, y, z) {
  return isAB ? new Vector(x, z, -y) : new Vector(x, y, z);
}

function tiltWord(a) {
  return tiltOutput.format(toDeg(a) + (isAB ? 90 : 0));
}

function tableWord(c) {
  return tableOutput.format(toDeg(c));
}

function forceXYZ() {
  xOutput.reset();
  yOutput.reset();
  zOutput.reset();
}

function forceAll() {
  forceXYZ();
  tiltOutput.reset();
  tableOutput.reset();
  feedOutput.reset();
  gMotionModal.reset();
}

/** The firmware frame equals the machine frame only when both rotary axes are at 0. */
function needsRTCP(section, abc) {
  return is5X && (isAB || section.isMultiAxis() || degFormat.getResultingValue(toDeg(abc.x)) != 0 || degFormat.getResultingValue(toDeg(abc.z)) != 0);
}

function setRTCP(on) {
  if (is5X && (rtcpOn != on)) {
    writeBlock(mFormat.format(on ? 851 : 850));
    rtcpOn = on;
    forceAll();
  }
}

function retract() {
  setRTCP(false);
  writeBlock(gFormat.format(53), gFormat.format(0), "Z" + xyzFormat.format(mm(getProperty("retractZ"))));
  forceAll();
}

function rotateTables(abc) {
  if (currentABC && Vector.diff(currentABC, abc).length < 1e-7) {
    return;
  }
  if (getProperty("parkXY")) {
    writeBlock(gFormat.format(53), gFormat.format(0),
      "X" + xyzFormat.format(mm(getProperty("parkX"))), "Y" + xyzFormat.format(mm(getProperty("parkY"))));
  }
  tiltOutput.reset();
  tableOutput.reset();
  writeBlock(gFormat.format(0), tiltWord(abc.x), tableWord(abc.z));
  currentABC = abc;
  forceAll();
}

// ---- Program -----------------------------------------------------------------------------------

function defineMachine() {
  // The sign of the axis vectors is for tables that turn by the right hand rule for positive angles, as the firmware does.
  var aAxis = createAxis({coordinate:0, table:true, axis:[-1, 0, 0],
    range:[getProperty("tiltMin") - 0.0001, getProperty("tiltMax") + 0.0001], preference:0, tcp:true});
  var cAxis = createAxis({coordinate:2, table:true, axis:[0, 0, -1], range:[-9999, 9999], cyclic:false, preference:0, tcp:true});
  machineConfiguration = new MachineConfiguration(aAxis, cAxis);
  // F is the speed of the tool tip relative to the part, the firmware does the rest
  machineConfiguration.setMultiAxisFeedrate(FEED_FPM, 9999.99, DPM_COMBINATION, 0.5, 1.0);
  setMachineConfiguration(machineConfiguration);
  optimizeMachineAngles2(OPTIMIZE_AXIS);
}

function onOpen() {
  var type = getProperty("machineType");
  is5X = type != "3X";
  isAB = type == "AB";
  tableOutput = createVariable({prefix:isAB ? "B" : "C"}, degFormat);
  parseToolLengths();

  if (is5X) {
    if (!(getProperty("tiltMin") <= 0 && getProperty("tiltMax") >= 0)) {
      error("Goc nghieng nho nhat phai <= 0 va goc lon nhat phai >= 0 (0 = mat ban nam ngang).");
      return;
    }
    defineMachine();
  } else {
    machineConfiguration = new MachineConfiguration();
    setMachineConfiguration(machineConfiguration);
  }

  if (programName) {
    writeComment(programName);
  }
  if (programComment) {
    writeComment(programComment);
  }
  if (is5X) {
    var shift = isAB ? 90 : 0;
    writeComment("May 5 truc A-" + (isAB ? "B" : "C") + ", A tu " + (getProperty("tiltMin") + shift) + " den " + (getProperty("tiltMax") + shift));
    writeComment("Can homing va nhap tam xoay 640-647 truoc khi chay");
    if (isAB) {
      writeComment("Toa do trong file: Y la chieu cao tinh tu mat ban, goc phoi G54 dat o tu the A0 B0");
    }
  } else {
    writeComment("May 3 truc");
  }

  writeBlock(gFormat.format(unit == MM ? 21 : 20), gFormat.format(90), gFormat.format(94), gFormat.format(17));
  if (is5X) {
    writeBlock(mFormat.format(850));
  }
}

function getSectionABC() {
  var zero = new Vector(0, 0, 0);
  if (currentSection.isMultiAxis()) {
    if (!is5X) {
      error("May 3 truc khong chay duoc duong dao nhieu truc.");
      return zero;
    }
    cancelTransformation();
    return currentSection.getInitialToolAxisABC();
  }

  var W = currentSection.workPlane;
  cancelTransformation();
  setRotation(W); // coordinates are always output in the setup frame
  if (isSameDirection(W.forward, new Vector(0, 0, 1))) {
    return zero;
  }
  if (!is5X) {
    error("May 3 truc chi chay duoc khi truc dao trung voi Z cua Setup.");
    return zero;
  }
  var abc = currentSection.getABCByPreference(machineConfiguration, W, currentABC ? currentABC : zero, ABC, PREFER_CLOSEST, ENABLE_ALL);
  if (!isSameDirection(machineConfiguration.getDirection(abc), W.forward)) {
    error("Huong dao nay nam ngoai goc nghieng cho phep. Kiem tra goc nho nhat / lon nhat trong post.");
  }
  return abc;
}

function changeTool() {
  setCoolant(COOLANT_OFF);
  writeBlock(mFormat.format(5));
  currentSpeed = undefined;

  var length = toolLength[tool.number];
  if (length == undefined) {
    if (is5X) {
      error("Chua khai bao chieu dai cho dao T" + tool.number + ". Nhap vao muc 4 cua post, vi du " + tool.number + "=0.");
      return;
    }
    warning("Dao T" + tool.number + " chua co chieu dai trong post, dang dung 0.");
    length = 0;
  }
  writeln("(MSG, Lap dao T" + tool.number + " D" + xyzFormat.format(tool.diameter) + " roi bam Cycle Start)");
  writeBlock(mFormat.format(0));
  writeBlock(gFormat.format(43.1), "Z" + xyzFormat.format(mm(length)));
}

function onSection() {
  var newTool = isFirstSection() || tool.number != getPreviousSection().getTool().number ||
    (currentSection.getForceToolChange && currentSection.getForceToolChange());
  var wcs = currentSection.workOffset > 0 ? currentSection.workOffset : 1;
  if (wcs > 6) {
    error("Chi dung duoc goc phoi 1 den 6 (G54 den G59).");
    return;
  }

  if (hasParameter("operation-comment") && getParameter("operation-comment")) {
    writeln("");
    writeComment(getParameter("operation-comment"));
  }

  var abc = getSectionABC();
  var useRTCP = needsRTCP(currentSection, abc);
  var stay = !newTool && !rtcpOn && !useRTCP && wcs == currentWCS;

  if (!stay) {
    retract();
  }
  if (newTool) {
    changeTool();
  }
  if (wcs != currentWCS) {
    writeBlock(gFormat.format(53 + wcs));
    currentWCS = wcs;
  }
  if (is5X) {
    rotateTables(abc);
    setCurrentABC(abc);
  }
  startSpindle();
  setCoolant(tool.coolant);

  forceAll();
  lastTable = abc.z;
  var p = getFramePosition(currentSection.getInitialPosition());
  if (useRTCP) {
    // X, Y and Z in one block: a move along Z only is not along the tool when the table is tilted
    var d = machineConfiguration.getDirection(abc);
    var distance = mm(getProperty("approach"));
    setRTCP(true);
    if (distance > 0) {
      move(0, new Vector(p.x + d.x * distance, p.y + d.y * distance, p.z + d.z * distance));
    }
    move(0, p);
  } else {
    if (stay && getCurrentPosition().z < p.z) {
      writeBlock(gMotionModal.format(0), zOutput.format(p.z));
    }
    writeBlock(gMotionModal.format(0), xOutput.format(p.x), yOutput.format(p.y));
    writeBlock(gMotionModal.format(0), zOutput.format(p.z));
  }
}

function startSpindle() {
  if (spindleSpeed <= 0) {
    return;
  }
  var changed = currentSpeed == undefined;
  if (changed || rpmFormat.areDifferent(spindleSpeed, currentSpeed)) {
    writeBlock("S" + rpmFormat.format(spindleSpeed), mFormat.format(tool.clockwise ? 3 : 4));
    if (getProperty("spindleDelay") > 0) {
      onDwell(getProperty("spindleDelay"));
    }
    currentSpeed = spindleSpeed;
  }
}

function setCoolant(coolant) {
  if (coolant === currentCoolant) {
    return;
  }
  if (coolant == COOLANT_OFF) {
    writeBlock(mFormat.format(9));
  } else if (coolant == COOLANT_FLOOD) {
    writeBlock(mFormat.format(8));
  } else if (coolant == COOLANT_MIST || coolant == COOLANT_AIR) {
    writeBlock(mFormat.format(7));
  } else {
    warning("Kieu lam mat nay khong duoc ho tro, dung M8.");
    writeBlock(mFormat.format(8));
  }
  currentCoolant = coolant;
}

// ---- Motion ------------------------------------------------------------------------------------

function move(g, p, a, c, feed) {
  var v = toFirmware(p.x, p.y, p.z);
  var words = [xOutput.format(v.x), yOutput.format(v.y), zOutput.format(v.z)];
  if (a != undefined) {
    words.push(tiltWord(a));
    words.push(tableWord(c));
    currentABC = new Vector(a, 0, c);
  }
  if (words.join("") == "") {
    return;
  }
  if (g == 0) {
    feedOutput.reset();
  }
  if (g != 0) {
    words.push(feedOutput.format(feed));
  }
  writeBlock(gMotionModal.format(g), formatWords(words));
}

function checkCompensation() {
  if (radiusCompensation != RADIUS_COMPENSATION_OFF) {
    error("grblHAL khong co bu ban kinh dao (G41/G42). Chon Compensation Type = In computer.");
  }
}

function onRadiusCompensation() {
  checkCompensation();
}

function onRapid(x, y, z) {
  move(0, new Vector(x, y, z));
}

function onLinear(x, y, z, feed) {
  move(1, new Vector(x, y, z), undefined, undefined, feed);
}

function checkJump(c) {
  if (lastTable != undefined && Math.abs(c - lastTable) > toRad(45)) {
    warning("Ban xoay quay " + Math.round(Math.abs(toDeg(c - lastTable))) + " do trong mot lenh khi dang gia cong. Xem lai doan nay tren trang mo phong.");
  }
  lastTable = c;
}

function onRapid5D(x, y, z, a, b, c) {
  if (!currentSection.isOptimizedForMachine()) {
    error("Duong dao nay khong tinh duoc goc xoay cho may.");
    return;
  }
  checkJump(c);
  move(0, new Vector(x, y, z), a, c);
}

function onLinear5D(x, y, z, a, b, c, feed) {
  if (!currentSection.isOptimizedForMachine()) {
    error("Duong dao nay khong tinh duoc goc xoay cho may.");
    return;
  }
  checkJump(c);
  move(1, new Vector(x, y, z), a, c, feed);
}

function onCircular(clockwise, cx, cy, cz, x, y, z, feed) {
  var plane = getCircularPlane();
  if (rtcpOn || (plane != PLANE_XY && plane != PLANE_ZX && plane != PLANE_YZ)) {
    linearize(tolerance);
    return;
  }
  var start = getCurrentPosition();
  var i = "I" + xyzFormat.format(cx - start.x);
  var j = "J" + xyzFormat.format(cy - start.y);
  var k = "K" + xyzFormat.format(cz - start.z);
  forceXYZ();
  gMotionModal.reset();
  writeBlock(
    gPlaneModal.format(plane == PLANE_XY ? 17 : (plane == PLANE_ZX ? 18 : 19)),
    gMotionModal.format(clockwise ? 2 : 3),
    xOutput.format(x), yOutput.format(y), zOutput.format(z),
    plane == PLANE_YZ ? "" : i, plane == PLANE_ZX ? "" : j, plane == PLANE_XY ? "" : k,
    feedOutput.format(feed)
  );
}

function onCyclePoint(x, y, z) {
  if (/tapping|fine-boring|back-boring|probing/.test(cycleType)) {
    error("Chu trinh '" + cycleType + "' khong chay duoc tren may nay.");
    return;
  }
  expandCyclePoint(x, y, z); // to G0 and G1, G81-G83 drill along Z of the part and not along a tilted tool
}

// ---- Other -------------------------------------------------------------------------------------

function onDwell(seconds) {
  writeBlock(gFormat.format(4), "P" + secFormat.format(seconds));
}

function onSpindleSpeed(speed) {
  writeBlock("S" + rpmFormat.format(speed));
  currentSpeed = speed;
}

function onComment(text) {
  writeComment(text);
}

function onPassThrough(text) {
  writeln(String(text));
}

function onCommand(command) {
  switch (command) {
  case COMMAND_STOP:
    writeBlock(mFormat.format(0));
    return;
  case COMMAND_OPTIONAL_STOP:
    writeBlock(mFormat.format(1));
    return;
  case COMMAND_STOP_SPINDLE:
    writeBlock(mFormat.format(5));
    currentSpeed = undefined;
    return;
  case COMMAND_START_SPINDLE:
    startSpindle();
    return;
  case COMMAND_COOLANT_ON:
    setCoolant(COOLANT_FLOOD);
    return;
  case COMMAND_COOLANT_OFF:
    setCoolant(COOLANT_OFF);
    return;
  case COMMAND_LOCK_MULTI_AXIS:
  case COMMAND_UNLOCK_MULTI_AXIS:
  case COMMAND_BREAK_CONTROL:
  case COMMAND_TOOL_MEASURE:
    return;
  }
  onUnsupportedCommand(command);
}

function onSectionEnd() {
  if (gPlaneModal.getCurrent() != undefined && gPlaneModal.getCurrent() != 17) {
    writeBlock(gPlaneModal.format(17));
  }
}

function onClose() {
  writeln("");
  retract();
  setCoolant(COOLANT_OFF);
  writeBlock(mFormat.format(5));
  if (is5X && getProperty("homeRotary")) {
    rotateTables(new Vector(0, 0, 0));
  }
  writeBlock(gFormat.format(49));
  writeBlock(mFormat.format(30));
}
