ELECT
    s.msfp_surveyid AS SurveyID,
    s.msfp_name AS SurveyName,
 
    r.activityid AS ResponseID,
    r.msfp_name AS ResponseName,
    r.msfp_respondent AS Respondent,
    r.msfp_respondentemailaddress AS RespondentEmail,
    r.msfp_submitdate AS SubmittedDate,
    r.msfp_npsscore AS NPSScore,
    r.msfp_sentiment AS Sentiment,
    r.msfp_surveyresponse AS SurveyResponse,
 
    i.activityid AS InvitationID,
    i.msfp_inviteemailaddress AS InvitationEmail,
    i.msfp_fromemailaddress AS SenderEmail,
    i.msfp_subject AS EmailSubject,
    i.msfp_emailmessage AS EmailBody,
    i.msfp_invitesentdate AS InvitationSentDate,
    i.msfp_invitestatus AS InvitationStatus
 
FROM msfp_surveyresponse AS r
 
INNER JOIN msfp_survey AS s
    ON r.msfp_surveyid = s.msfp_surveyid
 
LEFT JOIN msfp_surveyinvite AS i
    ON r.msfp_surveyinviteid = i.activityid
 
WHERE r.activityid = '5D28EEFE-81EE-F111-84E9-7CED8DA6A235';