const { onCall } = require("../lib/http");
const handlers = require("../lib/handlers");

module.exports = onCall(handlers.submitAttendance);
