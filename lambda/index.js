import { randomUUID } from "node:crypto";
import { DynamoDBClient } from "@aws-sdk/client-dynamodb";
import {
  DynamoDBDocumentClient,
  PutCommand,
  UpdateCommand,
} from "@aws-sdk/lib-dynamodb";
import {
  SESv2Client,
  SendEmailCommand,
} from "@aws-sdk/client-sesv2";

const db = DynamoDBDocumentClient.from(new DynamoDBClient({}));
const ses = new SESv2Client({});

const respond = (statusCode, body) => ({
  statusCode,
  headers: {
    "Content-Type": "application/json",
    "Cache-Control": "no-store",
    "Access-Control-Allow-Origin": process.env.ALLOWED_ORIGIN,
    "Vary": "Origin",
  },
  body: JSON.stringify(body),
});

const escapeHtml = (text) =>
  text.replace(/[&<>"']/g, (character) => ({
    "&": "&amp;",
    "<": "&lt;",
    ">": "&gt;",
    '"': "&quot;",
    "'": "&#39;",
  })[character]);

async function sendEmail(to, subject, text) {
  const result = await ses.send(new SendEmailCommand({
    FromEmailAddress: process.env.SENDER_EMAIL,
    Destination: { ToAddresses: [to] },
    Content: {
      Simple: {
        Subject: { Data: subject, Charset: "UTF-8" },
        Body: {
          Text: { Data: text, Charset: "UTF-8" },
          Html: {
            Data: `<div style="font-family:Arial,sans-serif;white-space:pre-wrap">${escapeHtml(text)}</div>`,
            Charset: "UTF-8",
          },
        },
      },
    },
  }));

  return result.MessageId;
}

export const handler = async (event) => {
  let input;

  try {
    const body = event.isBase64Encoded
      ? Buffer.from(event.body ?? "", "base64").toString("utf8")
      : event.body ?? "";

    if (Buffer.byteLength(body, "utf8") > 16000) {
      return respond(413, { message: "Your submission is too large." });
    }

    input = JSON.parse(body);
  } catch {
    return respond(400, { message: "Please submit valid JSON." });
  }

  if (!input || typeof input !== "object" || Array.isArray(input)) {
    return respond(400, { message: "Invalid form submission." });
  }

  // Hidden form field: real customers leave this empty.
  if (
    input.website !== undefined &&
    (typeof input.website !== "string" || input.website.trim() !== "")
  ) {
    return respond(400, { message: "Unable to accept this submission." });
  }

  const name = typeof input.name === "string" ? input.name.trim() : "";
  const email = typeof input.email === "string" ? input.email.trim() : "";
  const message =
    typeof input.message === "string" ? input.message.trim() : "";

  if (
    name.length < 2 ||
    name.length > 100 ||
    /[\r\n]/.test(name)
  ) {
    return respond(400, {
      message: "Enter a name between 2 and 100 characters.",
    });
  }

  if (
    email.length > 254 ||
    !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)
  ) {
    return respond(400, { message: "Enter a valid email address." });
  }

  if (message.length < 10 || message.length > 5000) {
    return respond(400, {
      message: "Enter a message between 10 and 5,000 characters.",
    });
  }

  const { TABLE_NAME, SENDER_EMAIL, BUSINESS_EMAIL } = process.env;

  if (!TABLE_NAME || !SENDER_EMAIL || !BUSINESS_EMAIL) {
    console.error("Missing required Lambda configuration.");
    return respond(500, { message: "The contact service is unavailable." });
  }

  const inquiryId = randomUUID();
  const createdAt = new Date().toISOString();

  try {
    await db.send(new PutCommand({
      TableName: TABLE_NAME,
      Item: {
        inquiryId,
        createdAt,
        name,
        email,
        message,
        emailStatus: "PENDING",
      },
      ConditionExpression: "attribute_not_exists(inquiryId)",
    }));
  } catch (error) {
    console.error("Inquiry save failed", { errorType: error.name });
    return respond(503, {
      message: "We could not save your inquiry. Please try again.",
    });
  }

  const results = await Promise.allSettled([
    sendEmail(
      email,
      `TravelEase: inquiry received — ${inquiryId}`,
      `Hello ${name},\n\nThank you for contacting TravelEase. ` +
      `We have received your inquiry.\n\n` +
      `Your reference: ${inquiryId}\n\nThe TravelEase Team`,
    ),
    sendEmail(
      BUSINESS_EMAIL,
      `TravelEase: new inquiry — ${inquiryId}`,
      `Reference: ${inquiryId}\nReceived: ${createdAt}\n` +
      `Name: ${name}\nEmail: ${email}\n\nMessage:\n${message}`,
    ),
  ]);

  const emailResults = results.map((result, index) => {
    const recipient = index === 0 ? "CUSTOMER" : "BUSINESS";

    if (result.status === "fulfilled") {
      return {
        recipient,
        status: "ACCEPTED_BY_SES",
        messageId: result.value ?? "",
      };
    }

        console.error("Email request failed", {
      inquiryId,
      recipient,
      errorType: result.reason?.name ?? "UnknownError",
      errorMessage: result.reason?.message ?? "No details available",
    });

    return { recipient, status: "FAILED" };
  });

  try {
    await db.send(new UpdateCommand({
      TableName: TABLE_NAME,
      Key: { inquiryId },
      UpdateExpression: "SET emailStatus = :status, emailResults = :results",
      ExpressionAttributeValues: {
        ":status": emailResults.every(
          (result) => result.status === "ACCEPTED_BY_SES",
        ) ? "ACCEPTED_BY_SES" : "NEEDS_ATTENTION",
        ":results": emailResults,
      },
    }));
  } catch (error) {
    console.error("Email status update failed", {
      inquiryId,
      errorType: error.name,
    });
  }

  // The inquiry is saved even if an email request failed.
  return respond(201, {
    message: "Your inquiry has been received.",
    inquiryId,
  });
};