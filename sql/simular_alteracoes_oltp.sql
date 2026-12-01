BEGIN;

WITH novo AS (
    INSERT INTO sales.salesorderheader (
        revisionnumber, orderdate, duedate, shipdate, status, onlineorderflag,
        purchaseordernumber, accountnumber, customerid, salespersonid, territoryid,
        billtoaddressid, shiptoaddressid, shipmethodid, creditcardid,
        creditcardapprovalcode, currencyrateid, subtotal, taxamt, freight, totaldue,
        comment, modifieddate)
    SELECT revisionnumber, current_date, current_date + 12, current_date + 7, status, onlineorderflag,
           purchaseordernumber, accountnumber, customerid, salespersonid, territoryid,
           billtoaddressid, shiptoaddressid, shipmethodid, creditcardid,
           creditcardapprovalcode, currencyrateid, subtotal, taxamt, freight, totaldue,
           'Pedido simulado para teste de carga incremental', now()
    FROM sales.salesorderheader
    WHERE salesorderid = 43659
    RETURNING salesorderid
)
INSERT INTO sales.salesorderdetail (salesorderid, carriertrackingnumber, orderqty, productid,
                                    specialofferid, unitprice, unitpricediscount, modifieddate)
SELECT novo.salesorderid, d.carriertrackingnumber, d.orderqty, d.productid,
       d.specialofferid, d.unitprice, d.unitpricediscount, now()
FROM sales.salesorderdetail d, novo
WHERE d.salesorderid = 43659;

UPDATE sales.salesorderdetail
SET orderqty = orderqty + 1, modifieddate = now()
WHERE salesorderdetailid = (SELECT MIN(salesorderdetailid) FROM sales.salesorderdetail WHERE salesorderid = 43660);

UPDATE production.product
SET listprice = ROUND(listprice * 1.05, 2), modifieddate = now()
WHERE productid = 776;

UPDATE person.person
SET lastname = lastname || ' Silva', modifieddate = now()
WHERE businessentityid = (SELECT personid FROM sales.customer WHERE customerid = 11000);

COMMIT;
